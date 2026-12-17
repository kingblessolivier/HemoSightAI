import torch
from torch import nn
from torchvision import models

BACKBONES = ("mobilenet_v2", "efficientnet_b0")


def build_model(name="mobilenet_v2", pretrained=True, dropout=0.3) -> nn.Module:
    if name == "mobilenet_v2":
        m = models.mobilenet_v2(weights=models.MobileNet_V2_Weights.IMAGENET1K_V2 if pretrained else None)
    elif name == "efficientnet_b0":
        m = models.efficientnet_b0(weights=models.EfficientNet_B0_Weights.IMAGENET1K_V1 if pretrained else None)
    else:
        raise ValueError(name)
    m.classifier = nn.Sequential(nn.Dropout(dropout), nn.Linear(m.classifier[-1].in_features, 1))
    return m


@torch.no_grad()
def embed(model: nn.Module, x: torch.Tensor) -> torch.Tensor:
    model.eval()
    return torch.flatten(nn.functional.adaptive_avg_pool2d(model.features(x), 1), 1)
