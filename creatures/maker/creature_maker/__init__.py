"""Alien Ocean creature maker: native Species record -> designed low-poly creature (glTF). See README.md."""
import os
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')      # its solves are thousands of tiny ones (a 2 x 2 for each triangle of the skin's chart): split over threads beside another build they took minutes instead of 0.2 s (24 Dec)
