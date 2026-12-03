from lib import ENTRIES
DROP = """beech_copper maple_sugar autumn_sparse elm chestnut cherry_pale apple_green peach_tree plum_tree tree_teal tree_golden tree_round_small tree_wide_low cherry_bare
birch_tall birch_leaning birch_old pine_cones pine_giant pine_snowy fir_dark spruce_snowy cypress_autumn cypress_old cedar_old sequoia_young
palm_oasis palm_young palm_coconut_lean fanpalm_dark banana_green banana_young jungle_vines mangrove_tall bamboo_dry bamboo_small willow_small baobab_young acacia_small
stump_small stump_burnt log_thin branches_autumn sapling_autumn sapling_staked bush_teal bush_small pebbles_sand lilypad_white""".split()
for d in DROP: del ENTRIES["nat_"+d]
