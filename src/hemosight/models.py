import torch
from torch import nn
from torchvision import models

from .preprocess import IMAGENET_MEAN, IMAGENET_STD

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


def _block(cin, cout):
    return nn.Sequential(nn.Conv2d(cin, cout, 3, padding=1, bias=False), nn.BatchNorm2d(cout), nn.ReLU6(inplace=True))


class EyelidNet(nn.Module):
    """MobileNetV2 encoder + small U-Net decoder. Input NHWC 0-255 RGB, output eyelid logits (N, 1, H, W)."""

    def __init__(self, pretrained=True):
        super().__init__()
        f = models.mobilenet_v2(weights=models.MobileNet_V2_Weights.IMAGENET1K_V2 if pretrained else None).features
        self.enc = nn.ModuleList([f[:2], f[2:4], f[4:7], f[7:14], f[14:18]])
        self.dec = nn.ModuleList([_block(320 + 96, 96), _block(96 + 32, 48), _block(48 + 24, 32), _block(32 + 16, 24)])
        self.head = nn.Conv2d(24, 1, 1)
        self.register_buffer("mean", torch.tensor(IMAGENET_MEAN).view(1, 3, 1, 1) * 255.0)
        self.register_buffer("std", torch.tensor(IMAGENET_STD).view(1, 3, 1, 1) * 255.0)

    def forward(self, image):
        x = (image.permute(0, 3, 1, 2) - self.mean) / self.std
        skips = []
        for e in self.enc:
            x = e(x)
            skips.append(x)
        for d, s in zip(self.dec, reversed(skips[:-1])):
            x = d(torch.cat([nn.functional.interpolate(x, size=s.shape[-2:], mode="bilinear", align_corners=False), s], 1))
        return nn.functional.interpolate(self.head(x), scale_factor=2, mode="bilinear", align_corners=False)
