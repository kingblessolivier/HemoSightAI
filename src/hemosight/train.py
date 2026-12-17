import copy
from dataclasses import dataclass

import numpy as np
import torch
from torch import nn
from torchvision.transforms import v2 as T

from .metrics import binary_metrics
from .models import build_model
from .preprocess import IMAGENET_MEAN, IMAGENET_STD


@dataclass
class TrainConfig:
    backbone: str = "mobilenet_v2"
    epochs: int = 20
    batch_size: int = 32
    lr_head: float = 1e-3
    lr_backbone: float = 2e-4
    weight_decay: float = 1e-4
    trainable_blocks: int = 4
    dropout: float = 0.3
    brightness: float = 0.10
    seed: int = 42


_MEAN = torch.tensor(IMAGENET_MEAN).view(1, 3, 1, 1)
_STD = torch.tensor(IMAGENET_STD).view(1, 3, 1, 1)


def _to_input(x_uint8: torch.Tensor) -> torch.Tensor:
    return (x_uint8.float() / 255.0 - _MEAN) / _STD


def augment(cfg: TrainConfig):
    # shape changes + small brightness only; no hue/saturation (it would erase the anemia colour cue)
    return T.Compose([T.RandomHorizontalFlip(), T.RandomVerticalFlip(),
                      T.RandomAffine(degrees=10, translate=(0.05, 0.05), scale=(0.9, 1.1)),
                      T.ColorJitter(brightness=cfg.brightness)])


@torch.no_grad()
def predict(model: nn.Module, imgs: np.ndarray, tta=True, bs=64) -> np.ndarray:
    """Probability of anemia for uint8 (N, H, W, 3); TTA = mean over 4 flips."""
    model.eval()
    x_all = torch.from_numpy(imgs).permute(0, 3, 1, 2).contiguous()
    out = []
    for i in range(0, len(x_all), bs):
        x = _to_input(x_all[i:i + bs])
        views = [x, x.flip(-1), x.flip(-2), x.flip(-1).flip(-2)] if tta else [x]
        out.append(torch.stack([torch.sigmoid(model(v).squeeze(1)) for v in views]).mean(0).numpy())
    return np.concatenate(out)


def fit(cfg: TrainConfig, x_tr, y_tr, x_va=None, y_va=None, keep_best=False):
    """Fine-tune the last blocks + new head. keep_best: keep the epoch with best validation AUROC."""
    torch.manual_seed(cfg.seed)
    gen = torch.Generator().manual_seed(cfg.seed)
    model = build_model(cfg.backbone, pretrained=True, dropout=cfg.dropout)
    for p in model.features.parameters():
        p.requires_grad = False
    for block in list(model.features.children())[-cfg.trainable_blocks:]:
        for p in block.parameters():
            p.requires_grad = True
    head = [p for n, p in model.named_parameters() if n.startswith("classifier")]
    body = [p for n, p in model.named_parameters() if not n.startswith("classifier") and p.requires_grad]
    opt = torch.optim.AdamW([{"params": head, "lr": cfg.lr_head}, {"params": body, "lr": cfg.lr_backbone}],
                            weight_decay=cfg.weight_decay)
    steps = cfg.epochs * int(np.ceil(len(y_tr) / cfg.batch_size))
    sched = torch.optim.lr_scheduler.OneCycleLR(opt, max_lr=[cfg.lr_head, cfg.lr_backbone], total_steps=steps, pct_start=0.15)
    pos = float(y_tr.sum())
    loss_fn = nn.BCEWithLogitsLoss(pos_weight=torch.tensor((len(y_tr) - pos) / pos))
    aug = augment(cfg)
    x_all = torch.from_numpy(x_tr).permute(0, 3, 1, 2).contiguous()
    y_all = torch.from_numpy(y_tr.astype(np.float32))
    history, best = [], (-1.0, None, 0)
    for ep in range(1, cfg.epochs + 1):
        model.train()
        for m in model.modules():  # frozen BatchNorm keeps its ImageNet statistics
            if isinstance(m, nn.BatchNorm2d) and not any(p.requires_grad for p in m.parameters()):
                m.eval()
        perm, total = torch.randperm(len(y_all), generator=gen), 0.0
        for i in range(0, len(perm), cfg.batch_size):
            idx = perm[i:i + cfg.batch_size]
            loss = loss_fn(model(_to_input(torch.stack([aug(x_all[j]) for j in idx]))).squeeze(1), y_all[idx])
            opt.zero_grad()
            loss.backward()
            opt.step()
            sched.step()
            total += loss.item() * len(idx)
        rec = dict(epoch=ep, train_loss=total / len(y_all))
        if x_va is not None:
            rec["val_auroc"] = binary_metrics(y_va, predict(model, x_va, tta=False))["auroc"]
            if keep_best and rec["val_auroc"] > best[0]:
                best = (rec["val_auroc"], copy.deepcopy(model.state_dict()), ep)
        history.append(rec)
    if keep_best and best[1] is not None:
        model.load_state_dict(best[1])
    return model, history, best[2]
