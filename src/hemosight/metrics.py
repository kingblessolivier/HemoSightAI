import numpy as np
import pandas as pd
from sklearn.metrics import confusion_matrix, roc_auc_score

COLS = ["n", "threshold", "tp", "fn", "fp", "tn", "recall", "specificity", "precision", "f1", "accuracy", "auroc"]


def binary_metrics(y, p, threshold=0.5) -> dict:
    y, p = np.asarray(y).astype(int), np.asarray(p, float)
    tn, fp, fn, tp = confusion_matrix(y, (p >= threshold).astype(int), labels=[0, 1]).ravel()
    rec = tp / (tp + fn) if tp + fn else np.nan
    prec = tp / (tp + fp) if tp + fp else 0.0
    auc = roc_auc_score(y, p) if len(set(y)) == 2 and np.ptp(p) > 0 else np.nan
    return dict(n=len(y), threshold=threshold, tp=tp, fn=fn, fp=fp, tn=tn, recall=rec,
                specificity=tn / (tn + fp) if tn + fp else np.nan, precision=prec,
                f1=2 * prec * rec / (prec + rec) if prec + rec else 0.0, accuracy=(tp + tn) / len(y), auroc=auc)


def bootstrap_ci(y, p, threshold=0.5, metric="recall", n=2000, seed=0) -> str:
    rng = np.random.default_rng(seed)
    y, p = np.asarray(y), np.asarray(p)
    vals = []
    for _ in range(n):
        i = rng.integers(0, len(y), len(y))
        if len(set(y[i])) == 2:
            vals.append(binary_metrics(y[i], p[i], threshold)[metric])
    lo, hi = np.nanpercentile(vals, [2.5, 97.5])
    return f"{lo:.2f}-{hi:.2f}"


def threshold_for_recall(y, p, target=0.80) -> float:
    """Highest threshold with recall >= target."""
    for t in np.unique(np.round(p, 6))[::-1]:
        if binary_metrics(y, p, t)["recall"] >= target:
            return float(t)
    return 0.0


def table(rows: dict) -> pd.DataFrame:
    return pd.DataFrame(rows).T[COLS].astype(float)
