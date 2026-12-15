"""CNN models (PyTorch / torchvision), pretrained on ImageNet, with a 1-output head.

The output is one logit; sigmoid(logit) is the probability that the child is anemic.
"""
from __future__ import annotations

import torch
from torch import nn
from torchvision import models

BACKBONES = ("mobilenet_v2", "efficientnet_b0")


def build_model(name: str = "mobilenet_v2", pretrained: bool = True, dropout: float = 0.3) -> nn.Module:
    """Return a torchvision backbone whose classifier is replaced by Dropout + Linear(features, 1)."""
    if name == "mobilenet_v2":
        w = models.MobileNet_V2_Weights.IMAGENET1K_V2 if pretrained else None
        m = models.mobilenet_v2(weights=w)
        n_feat = m.classifier[-1].in_features
        m.classifier = nn.Sequential(nn.Dropout(dropout), nn.Linear(n_feat, 1))
    elif name == "efficientnet_b0":
        w = models.EfficientNet_B0_Weights.IMAGENET1K_V1 if pretrained else None
        m = models.efficientnet_b0(weights=w)
        n_feat = m.classifier[-1].in_features
        m.classifier = nn.Sequential(nn.Dropout(dropout), nn.Linear(n_feat, 1))
    else:
        raise ValueError(f"unknown backbone {name!r}; choose from {BACKBONES}")
    return m


def freeze_backbone(model: nn.Module, trainable_last_blocks: int = 0) -> None:
    """Freeze all feature layers except the last `trainable_last_blocks` blocks; head stays trainable."""
    feats = model.features
    for p in feats.parameters():
        p.requires_grad = False
    if trainable_last_blocks > 0:
        for block in list(feats.children())[-trainable_last_blocks:]:
            for p in block.parameters():
                p.requires_grad = True


@torch.no_grad()
def embed(model: nn.Module, x: torch.Tensor) -> torch.Tensor:
    """Pooled backbone features (before the head), shape (N, n_features)."""
    f = model.features(x)
    return torch.flatten(nn.functional.adaptive_avg_pool2d(f, 1), 1)
