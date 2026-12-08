"""Small field-sculpt operations for coloured skin, closed forms and tapered filaments."""
import numpy as np
from sculpt import Model, rgb
from field_finish import save_field_sculpt


class FieldSculpt(Model):
    def oval(self, p, radii, color, finish="matte", sides=22):
        self.orb(p, radii, color, finish=finish, sides=sides, rings=max(9, sides // 2))

    def filament(self, controls, color, finish="matte", sides=10):
        self.sweep([(*p[:3], p[3], p[3]) for p in controls], color, finish=finish, sides=sides)

    def bake(self, name):
        save_field_sculpt(self, name, signal=.65)


def tint(a, b, weight):
    return rgb(a) + (rgb(b) - rgb(a)) * np.clip(weight, 0, 1)[..., None]
