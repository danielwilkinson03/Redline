"""Makes the one small texture the road and water share: tileable noise.

Red = fine grain, green = broad patches, blue = ripples.
"""
import os

import bpy
import numpy as np


def noise(size, low, high, seed):
    """Tileable noise containing only waves between `low` and `high` cycles per tile."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((size, size)))
    k = np.fft.fftfreq(size) * size
    r = np.hypot(*np.meshgrid(k, k))
    f[(r < low) | (r > high)] = 0
    v = np.fft.ifft2(f).real
    return np.clip(0.5 + v / v.std() * 0.18, 0, 1)


def main(out_dir, size=256):
    px = np.ones((size, size, 4), np.float32)
    px[..., 0] = noise(size, 24, 110, 1)
    px[..., 1] = noise(size, 1, 6, 2)
    px[..., 2] = noise(size, 6, 20, 3)
    img = bpy.data.images.new("noise", size, size, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = f"{out_dir}/materials/noise.png"
    img.file_format = "PNG"
    img.save()


if __name__ == "__main__":
    main(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/models"))
