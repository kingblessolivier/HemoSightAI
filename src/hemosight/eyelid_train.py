"""Train the eyelid finder on Eyes-defy-anemia (full eye photo + hand-traced palpebral conjunctiva).

Run from src/:  python -m hemosight.eyelid_train ../data/interim/eyelid_pairs.csv ../models/eyelid
pairs.csv (made by notebooks/07): photo, mask, patient, country, split
"""
import csv
import json
import sys
import time
from pathlib import Path

import cv2
import numpy as np
import torch

from .eyelid import SIZE, letterbox
from .models import EyelidNet

LOAD_SIDE = 1024
EPOCHS = 60
BATCH = 12
torch.set_num_threads(10)
rng = np.random.default_rng(0)


def load(rows):
    out = []
    for r in rows:
        img = cv2.cvtColor(cv2.imread(r["photo"]), cv2.COLOR_BGR2RGB)
        m = cv2.imread(r["mask"], cv2.IMREAD_GRAYSCALE) > 0
        s = LOAD_SIDE / max(img.shape[:2])
        if s < 1:
            img = cv2.resize(img, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
            m = cv2.resize(m.astype(np.uint8), (img.shape[1], img.shape[0]), interpolation=cv2.INTER_NEAREST) > 0
        out.append((img, m))
    return out


def view(img, m, zoom):
    """Random training view: whole photo (pass 1) or a crop around the eyelid (pass 2)."""
    h, w = m.shape
    if zoom:
        ys, xs = np.where(m)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        mg = rng.uniform(0.05, 0.6)
        my, mx = int((y1 - y0) * mg) + 8, int((x1 - x0) * mg) + 8
        y0, y1 = max(0, y0 - my - rng.integers(0, my + 1)), min(h, y1 + my + rng.integers(0, my + 1))
        x0, x1 = max(0, x0 - mx - rng.integers(0, mx + 1)), min(w, x1 + mx + rng.integers(0, mx + 1))
    else:
        f = rng.uniform(0.6, 1.0)
        ch, cw = int(h * f), int(w * f)
        y0, x0 = rng.integers(0, h - ch + 1), rng.integers(0, w - cw + 1)
        y1, x1 = y0 + ch, x0 + cw
    img, m = img[y0:y1, x0:x1], m[y0:y1, x0:x1]
    a = rng.uniform(-25, 25)
    M = cv2.getRotationMatrix2D((img.shape[1] / 2, img.shape[0] / 2), a, 1.0)
    img = cv2.warpAffine(img, M, img.shape[1::-1], flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    m = cv2.warpAffine(m.astype(np.uint8), M, m.shape[::-1], flags=cv2.INTER_NEAREST)
    if rng.random() < 0.5:
        img, m = img[:, ::-1], m[:, ::-1]
    hsv = cv2.cvtColor(np.ascontiguousarray(img), cv2.COLOR_RGB2HSV).astype(np.float32)
    hsv[..., 0] = (hsv[..., 0] + rng.uniform(-4, 4)) % 180
    hsv[..., 1] *= rng.uniform(0.8, 1.2)
    hsv[..., 2] *= rng.uniform(0.7, 1.3)
    img = cv2.cvtColor(np.clip(hsv, 0, 255).astype(np.uint8), cv2.COLOR_HSV2RGB)
    sq, s = letterbox(img)
    sm = np.zeros((SIZE, SIZE), np.float32)
    mh, mw = max(1, round(m.shape[0] * s)), max(1, round(m.shape[1] * s))
    sm[:mh, :mw] = cv2.resize(np.ascontiguousarray(m).astype(np.float32), (mw, mh), interpolation=cv2.INTER_LINEAR)
    return sq, sm


def batch(data, idx):
    xs, ys = zip(*(view(*data[i], zoom=rng.random() < 0.5) for i in idx))
    return torch.from_numpy(np.stack(xs).astype(np.float32)), torch.from_numpy(np.stack(ys))[:, None]


def loss_fn(logits, y):
    p = torch.sigmoid(logits)
    dice = 1 - (2 * (p * y).sum((1, 2, 3)) + 1) / (p.sum((1, 2, 3)) + y.sum((1, 2, 3)) + 1)
    return torch.nn.functional.binary_cross_entropy_with_logits(logits, y) + dice.mean()


@torch.no_grad()
def val_iou(model, data):
    global rng
    model.eval()
    ious, saved, rng = [], rng, np.random.default_rng(123)
    for img, m in data:
        for zoom in (False, True):
            sq, sm = view(img, m, zoom)
            p = torch.sigmoid(model(torch.from_numpy(sq[None].astype(np.float32))))[0, 0].numpy() > 0.5
            t = sm > 0.5
            ious.append((p & t).sum() / max(1, (p | t).sum()))
    rng = saved
    return float(np.mean(ious))


def main(pairs, out):
    out.mkdir(parents=True, exist_ok=True)
    rows = list(csv.DictReader(open(pairs)))
    tr = load([r for r in rows if r["split"] == "train"])
    va = load([r for r in rows if r["split"] == "val"])
    print(f"train {len(tr)}  val {len(va)}", flush=True)
    torch.manual_seed(0)
    model = EyelidNet(pretrained=True)
    opt = torch.optim.AdamW([{"params": model.enc.parameters(), "lr": 3e-4},
                             {"params": list(model.dec.parameters()) + list(model.head.parameters()), "lr": 2e-3}],
                            weight_decay=1e-4)
    steps = EPOCHS * int(np.ceil(len(tr) / BATCH))
    sched = torch.optim.lr_scheduler.OneCycleLR(opt, max_lr=[3e-4, 2e-3], total_steps=steps, pct_start=0.1)
    best, log = -1, []
    for ep in range(EPOCHS):
        model.train()
        t0, tot = time.time(), 0.0
        order = rng.permutation(len(tr))
        for i in range(0, len(order), BATCH):
            x, y = batch(tr, order[i:i + BATCH])
            loss = loss_fn(model(x), y)
            opt.zero_grad()
            loss.backward()
            opt.step()
            sched.step()
            tot += float(loss) * len(x)
        iou = val_iou(model, va)
        log.append(dict(epoch=ep + 1, loss=tot / len(tr), val_iou=iou, seconds=round(time.time() - t0)))
        print(json.dumps(log[-1]), flush=True)
        if iou > best:
            best = iou
            torch.save(model.state_dict(), out / "eyelid.pt")
    (out / "eyelid_train_log.json").write_text(json.dumps(dict(best_val_iou=best, epochs=log), indent=2))


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
