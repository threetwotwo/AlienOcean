"""A head whose record says how the skin round its eye faces is not turned to the scans' line (28 Dec, glassy sweeper: its eye lies lower than any other's, and turned to that line its head was a third wider over the eye
than under it; seen from the front the eyes leaned in and ended in points)."""
import copy
import json
import os

HERE = os.path.dirname(__file__)


def test_a_low_eye_looks_where_its_record_says(tmp_path):
    from creature_maker.form import Form
    from creature_maker.record import adapt
    REC = os.path.join(HERE, '../records/parapriacanthus_ransonneti.json'); D = json.load(open(REC)); eye = D['record']['skeleton']['eye']; assert eye['skin_up'] is not None
    eye['y'] = -4.0      # (set low on purpose: read anew on 2 Jan 2027 the living one's eye stands higher and needs no holding, so taking the word away proved nothing)
    json.dump(D, open(tmp_path / 'low.json', 'w')); REC = str(tmp_path / 'low.json')
    O = Form(adapt(REC)).ORBIT; assert abs(O['head_turn']) < 0.02 and abs(O['skin_up_deg']) < 6, O
    P = copy.deepcopy(D); del P['record']['skeleton']['eye']['skin_up']; json.dump(P, open(tmp_path / 'p.json', 'w')); assert Form(adapt(str(tmp_path / 'p.json'))).ORBIT['head_turn'] < -0.1      # (planted: without the word the line turns it)
