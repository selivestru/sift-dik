# Рельеф герба Ярости из art/skills/fury.webp: яркость хранит расстояние до края силуэта.
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

SIZE = 1024
icon = Image.open("art/skills/fury.webp").getchannel("A").resize((SIZE, SIZE), Image.LANCZOS)
shape = np.asarray(icon) > 127
distance = gaussian_filter(distance_transform_edt(shape) - distance_transform_edt(~shape), 3)
level = np.clip(.5 + distance / SIZE * 4, 0, 1)
relief = Image.fromarray((level * 255).astype("uint8"))
relief.resize((512, 512), Image.BOX).save("art/skills/fury_relief.png")
