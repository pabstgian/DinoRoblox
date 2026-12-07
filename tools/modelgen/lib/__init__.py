"""Dino-Bauteil-Bibliothek (Klotz-Stil). Anleitung: docs/modelle.md

    from lib import *      # in tools/modelgen/dinos/<Id>.py
"""
from .core import (Dino, Frame, Part, IDENT, SIDES, LOD_CORE, LOD_DETAIL, pitch, yaw, roll, rot, flip_down,
                   mirror_rot, R, vadd, vsub, vmul, vlerp, vlen, rot_to_dir, rot_x_to_dir, WEDGE_FWD, WEDGE_BACK,
                   WEDGE_UNDER_BACK, WEDGE_UNDER_FWD, GABLE_L, GABLE_R, GABLE_DOWN_L, GABLE_DOWN_R)
from .palette import ROLES, REX_PALETTE, palette, mix_palettes, lighten, darken, hue_shift, mix, rgb
from .spine import spine, spine_path, Spine, spine_preset, SPINE_PRESETS
from .heads import (theropod_head, beak_head, sauropod_head, ceratopsian_head, pterosaur_head, marine_head,
                    dome_head, crest_head, HeadKit, eye, tooth, teeth_row, blunt_teeth)
from .heads_carn import (tyrant_skull, carcharo_skull, abeli_skull, spino_skull, raptor_skull, basal_skull,
                         megalo_skull, synapsid_skull, rauisuchian_skull, monitor_skull, bird_skull, CARN_SKULLS,
                         fang, fang_row, carn_eye, lower_jaw, hgable)
from .limbs import leg, biped_legs, quad_legs, arms, wings, flippers, LEG_STYLES, ARM_STYLES
from .features import (horns, frill, back_plates, tail_spikes, sail, dorsal_fin, tail_fin, club_tail, armor_plates,
                       feathers, feather_crest, head_crest, shoulder_spikes, scutes, spots, curved_horn, along,
                       feather_coat)
from .recipe import C, assemble, hybrid, derive, pick_features, load_recipe, load_module, load_frozen
from .export import export_luau, export_forma, render_preview, roblox_data, STUDS_PER_UNIT
from .checks import validate
