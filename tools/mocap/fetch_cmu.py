"""Download the CMU mocap clips the gait checks use (cgspeed BVH conversion, mirrored on GitHub).
python3 fetch_cmu.py [dest_dir]   (default ~/.cache/mocap/cmu). Licence: CMU "free for use in research and commercial
projects"; credit line in README.md. Skips files already there."""
import os, sys, urllib.request

CLIPS = {
    "walk": ["16_15", "16_16", "16_31", "02_01", "105_29", "105_31"],
    "run": ["16_35", "16_36", "02_03", "09_01", "09_02"],
    "moves": ["13_01", "14_27", "13_35", "13_33", "16_05", "13_11"],
    "swim_prone": ["126_03", "126_06", "126_10"],
}
URL = "https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/%03d/%s.bvh"


def fetch(dest):
    os.makedirs(dest, exist_ok=True)
    for group in CLIPS.values():
        for c in group:
            p = os.path.join(dest, c + ".bvh")
            if os.path.exists(p) and os.path.getsize(p) > 1000:
                continue
            urllib.request.urlretrieve(URL % (int(c.split("_")[0]), c), p)
            print("fetched", c)
    return dest


if __name__ == "__main__":
    print(fetch(sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.cache/mocap/cmu")))
