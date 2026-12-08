"""ProvisioningTrainer's tests: unit tests of its pure files, and whole-addon simulations against the core's fake
client (core/testing/fake_eso.lua), including levelling from rank 1 to 50.

Usage: py -3 tests/run.py   (needs lupa: py -3 -m pip install lupa; and the core submodule:
git submodule update --init)
"""

import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "core", "testing"))
import harness  # noqa: E402

SUITES = [("ProvisioningTrainer", ["Logic/Candidates.lua", "XpDefaults.lua"], ["tests/provisioning_test.lua"])]
SIMS = [
    ("ProvisioningTrainer", "tests/sim_provisioning_setup.lua", "tests/sim_provisioning.lua"),
    ("ProvisioningTrainer", "tests/sim_provisioning_setup.lua", "tests/sim_provisioning_xp.lua"),
]

if __name__ == "__main__":
    harness.main(harness.Repo(ROOT), suites=SUITES, sims=SIMS)
