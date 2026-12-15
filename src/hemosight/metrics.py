"""Evaluation metrics. The anemic class (label 1) is the positive class throughout.

Recall on the anemic class comes first: missing an anemic child is the worst error.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
from sklearn.metrics import confusion_matrix, roc_auc_score


def binary_metrics(y_true, y_prob, threshold: float = 0.5) -> dict:
    """Confusion matrix and the usual scores at one decision threshold."""
    y_true = np.asarray(y_true).astype(int)
    y_prob = np.asarray(y_prob, dtype=float)
    y_pred = (y_prob >= threshold).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, y_pred, labels=[0, 1]).ravel()
    recall = tp / (tp + fn) if tp + fn else float("nan")
    precision = tp / (tp + fp) if tp + fp else 0.0
    f1 = 2 * precision * recall / (precision + recall) if precision + recall else 0.0
    spec = tn / (tn + fp) if tn + fp else float("nan")
    try:
        auc = roc_auc_score(y_true, y_prob) if len(set(y_true)) == 2 and len(set(np.round(y_prob, 12))) > 1 else float("nan")
    except ValueError:
        auc = float("nan")
    return dict(n=len(y_true), threshold=threshold, tp=int(tp), fn=int(fn), fp=int(fp), tn=int(tn),
                recall=recall, precision=precision, f1=f1, specificity=spec,
                accuracy=(tp + tn) / len(y_true), auroc=auc)


def bootstrap_ci(y_true, y_prob, threshold=0.5, metric="recall", n_boot=2000, seed=0) -> tuple[float, float]:
    """95% bootstrap confidence interval for one metric (resampling photos with replacement)."""
    rng = np.random.default_rng(seed)
    y_true, y_prob = np.asarray(y_true), np.asarray(y_prob)
    vals = []
    for _ in range(n_boot):
        i = rng.integers(0, len(y_true), len(y_true))
        if len(set(y_true[i])) < 2:
            continue
        vals.append(binary_metrics(y_true[i], y_prob[i], threshold)[metric])
    vals = np.array(vals, dtype=float)
    vals = vals[~np.isnan(vals)]
    return float(np.percentile(vals, 2.5)), float(np.percentile(vals, 97.5))


def threshold_for_recall(y_true, y_prob, target: float = 0.80) -> float:
    """Highest threshold whose recall on (y_true, y_prob) is at least `target`.

    Use on the validation set only. A higher threshold means fewer false alarms, so we
    take the highest one that still catches the target share of anemic children.
    """
    y_true, y_prob = np.asarray(y_true), np.asarray(y_prob)
    for t in np.unique(np.round(y_prob, 6))[::-1]:
        if binary_metrics(y_true, y_prob, t)["recall"] >= target:
            return float(t)
    return 0.0


def metrics_table(rows: dict[str, dict]) -> pd.DataFrame:
    """{model name: binary_metrics(...)} -> tidy table for reports."""
    df = pd.DataFrame(rows).T
    cols = ["n", "threshold", "tp", "fn", "fp", "tn", "recall", "precision", "f1", "specificity", "accuracy", "auroc"]
    return df[cols]
