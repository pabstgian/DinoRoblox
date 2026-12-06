"""Dino-Bauteil-Bibliothek (Klotz-Stil). Anleitung: docs/modelle.md

    from lib import *      # in tools/modelgen/dinos/<Id>.py
"""
from .core import (Dino, Frame, Part, IDENT, SIDES, LOD_CORE, LOD_DETAIL, pitch, yaw, roll, rot, flip_down,
                   mirror_rot, R, vadd, vsub, vmul, vlerp, vlen, rot_to_dir, rot_x_to_dir)
from .palette import ROLES, REX_PALETTE, palette, mix_palettes, lighten, darken, hue_shift, mix, rgb
from .spine import spine, spine_path, Spine
from .heads import (theropod_head, beak_head, sauropod_head, ceratopsian_head, pterosaur_head, marine_head,
                    dome_head, crest_head, HeadKit, eye, tooth, teeth_row, blunt_teeth)
from .limbs import leg, biped_legs, quad_legs, arms, wings, flippers
from .features import (horns, frill, back_plates, tail_spikes, sail, dorsal_fin, tail_fin, club_tail, armor_plates,
                       feathers, feather_crest, head_crest, shoulder_spikes, scutes, spots, curved_horn, along)
from .recipe import C, assemble, hybrid, derive, pick_features, load_recipe, load_module
from .export import export_luau, export_forma, render_preview, roblox_data, STUDS_PER_UNIT
from .checks import validate
