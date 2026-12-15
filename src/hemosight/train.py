"""Fine-tuning loop for the CNN (CPU friendly).

Images are prepared once (preprocess.prepare_conjunctiva) and kept in memory as uint8.
Augmentation is applied per batch on tensors.

Augmentation policy (decision D15): geometry plus mild brightness only. Finding G8/G9 in
the data-quality log showed the anemia colour difference is small; hue or saturation
jitter would erase it.
"""
from __future__ import annotations

import copy
import time
from dataclasses import dataclass, field

import numpy as np
import torch
from torch import nn
from torchvision.transforms import v2 as T

from .metrics import binary_metrics
from .models import build_model, freeze_backbone
from .preprocess import IMAGENET_MEAN, IMAGENET_STD


@dataclass
class TrainConfig:
    backbone: str = "mobilenet_v2"
    epochs: int = 20
    batch_size: int = 32
    lr_head: float = 1e-3
    lr_backbone: float = 2e-4
    weight_decay: float = 1e-4
    trainable_last_blocks: int = 4
    dropout: float = 0.3
    brightness: float = 0.10
    seed: int = 42
    log: list = field(default_factory=list)


def make_augment(cfg: TrainConfig) -> T.Compose:
    return T.Compose([
        T.RandomHorizontalFlip(),
        T.RandomVerticalFlip(),
        T.RandomAffine(degrees=10, translate=(0.05, 0.05), scale=(0.9, 1.1)),
        T.ColorJitter(brightness=cfg.brightness),  # brightness only; no hue / saturation (D15)
    ])


_MEAN = torch.tensor(IMAGENET_MEAN).view(1, 3, 1, 1)
_STD = torch.tensor(IMAGENET_STD).view(1, 3, 1, 1)


def to_input(batch_uint8: torch.Tensor) -> torch.Tensor:
    """uint8 (N,3,H,W) -> normalised float."""
    return (batch_uint8.float() / 255.0 - _MEAN) / _STD


@torch.no_grad()
def predict_proba(model: nn.Module, imgs: np.ndarray, batch_size: int = 64, tta: bool = True) -> np.ndarray:
    """Probabilities for uint8 images (N,H,W,3). TTA averages the 4 flips."""
    model.eval()
    x_all = torch.from_numpy(imgs).permute(0, 3, 1, 2).contiguous()
    out = []
    for i in range(0, len(x_all), batch_size):
        x = to_input(x_all[i:i + batch_size])
        views = [x] if not tta else [x, x.flip(-1), x.flip(-2), x.flip(-1).flip(-2)]
        p = torch.stack([torch.sigmoid(model(v).squeeze(1)) for v in views]).mean(0)
        out.append(p.numpy())
    return np.concatenate(out)


def fit(cfg: TrainConfig, imgs_tr: np.ndarray, y_tr: np.ndarray, imgs_va: np.ndarray | None = None,
        y_va: np.ndarray | None = None, select_best: bool = False, verbose: bool = True):
    """Train one model. Returns (model, history).

    If select_best and validation data are given, the weights from the epoch with the best
    validation AUROC are kept (model selection on validation only, never on test).
    """
    torch.manual_seed(cfg.seed)
    np.random.seed(cfg.seed)
    gen = torch.Generator().manual_seed(cfg.seed)
    model = build_model(cfg.backbone, pretrained=True, dropout=cfg.dropout)
    freeze_backbone(model, cfg.trainable_last_blocks)
    head = [p for n, p in model.named_parameters() if n.startswith("classifier") and p.requires_grad]
    body = [p for n, p in model.named_parameters() if not n.startswith("classifier") and p.requires_grad]
    opt = torch.optim.AdamW([{"params": head, "lr": cfg.lr_head}, {"params": body, "lr": cfg.lr_backbone}],
                            weight_decay=cfg.weight_decay)
    steps = cfg.epochs * int(np.ceil(len(y_tr) / cfg.batch_size))
    sched = torch.optim.lr_scheduler.OneCycleLR(opt, max_lr=[cfg.lr_head, cfg.lr_backbone], total_steps=steps, pct_start=0.15)
    pos = float(y_tr.sum())
    loss_fn = nn.BCEWithLogitsLoss(pos_weight=torch.tensor((len(y_tr) - pos) / pos))  # balance classes
    aug = make_augment(cfg)
    x_all = torch.from_numpy(imgs_tr).permute(0, 3, 1, 2).contiguous()
    y_all = torch.from_numpy(y_tr.astype(np.float32))
    history, best = [], (-1.0, None, -1)
    for ep in range(cfg.epochs):
        model.train()
        # keep frozen BatchNorm layers in eval mode so their statistics are not changed
        for m in model.modules():
            if isinstance(m, nn.BatchNorm2d) and not any(p.requires_grad for p in m.parameters()):
                m.eval()
        t0, total = time.time(), 0.0
        perm = torch.randperm(len(y_all), generator=gen)
        for i in range(0, len(perm), cfg.batch_size):
            idx = perm[i:i + cfg.batch_size]
            xb = torch.stack([aug(x_all[j]) for j in idx])
            loss = loss_fn(model(to_input(xb)).squeeze(1), y_all[idx])
            opt.zero_grad()
            loss.backward()
            opt.step()
            sched.step()
            total += loss.item() * len(idx)
        rec = dict(epoch=ep + 1, train_loss=total / len(y_all), seconds=round(time.time() - t0, 1))
        if imgs_va is not None:
            p = predict_proba(model, imgs_va, tta=False)
            m = binary_metrics(y_va, p)
            rec.update(val_auroc=m["auroc"], val_recall=m["recall"], val_f1=m["f1"])
            if select_best and m["auroc"] > best[0]:
                best = (m["auroc"], copy.deepcopy(model.state_dict()), ep + 1)
        history.append(rec)
        if verbose:
            print({k: (round(v, 3) if isinstance(v, float) else v) for k, v in rec.items()})
    if select_best and best[1] is not None:
        model.load_state_dict(best[1])
        history.append(dict(selected_epoch=best[2], selected_val_auroc=best[0]))
    return model, history
