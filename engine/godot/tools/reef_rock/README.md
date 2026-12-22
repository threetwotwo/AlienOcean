# Reef rock, grown (0.2.0, 22 Dec 2026)

Every standing rock of the lagoon (heads, pinnacles, later the arch) comes from one grower and one record per rock. Form and coat are made together.

    . venv/bin/activate          # numpy, numba, scipy, trimesh, xatlas, fast_simplification, pillow
    python3 grow_head.py  <record.json> grown.npz --cell 0.0125 --seed 21     # the rock as a distance field
    python3 finish_head.py grown.npz <record.json> <piece name> <out dir>     # <name>.glb + T_<name>_{BC,N,ORM}.png
    python3 check_head.py  <name>.glb <record.json>                            # the pass numbers; every line must say PASS

- **grow_head.py**: masses found and meet (coral growth, smooth unions), coral seats rise as broad low domes, the undercut is worn where the
  record says, joint blocks break off and leave plain faces, wear rounds only what sticks out. `--cell 0.02` is the quick try (40 s).
- **finish_head.py**: 30,000 triangles, watertight, normals from the field, colour by zones of light (sun, wall, deep), few crust families, pits,
  bites; `_TRI` collision skin of about 3,000 triangles inside the piece.
- **check_head.py**: high points, longest straight top edge, undercut, seats, footprint, mesh, collision.
- **grid.py**: the numba kernels.
- Records: project files `plans/rock/records/`. The numbers they must meet and why: `plans/rock/PLAN.md`.
- The game reads the coat from `T_<name>_BC.png` beside the piece's own maps (world_dress/dress_cell.gd `_baked_material`); a piece without one
  keeps its vertex colour.
- A store piece is never overwritten: a new growth is a new name (`v8_bommie_T3_g4`), the layout manifest picks it.
