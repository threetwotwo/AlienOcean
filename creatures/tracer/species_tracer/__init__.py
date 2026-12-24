"""Reads a species' shape and coat off photos into its record. The maker's own rule for moving a head with its body (creature_maker.reseat) is shared, not copied."""
import os, sys
_MAKER = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'maker')
if _MAKER not in sys.path: sys.path.append(_MAKER)
