import numpy as np
import pytest

from truss_model import (Structure, default_structure, forces_against_load_angle, load_vector,
                         solve_structure)

E, S, P, ALPHA = 210e9, 1e-4, 10e3, np.radians(30)


def handout_solution():
    structure = default_structure()
    loads = load_vector(structure, node=0, P=P, alpha=ALPHA)
    return structure, loads, solve_structure(structure, E, S, loads)


def test_default_truss_gives_the_report_values():
    _structure, _loads, solution = handout_solution()
    assert solution["stable"]
    np.testing.assert_allclose(solution["q"][:2] * 1e3, [0.2416, 0.3367], atol=1e-4)
    np.testing.assert_allclose(solution["forces"] / 1e3, [6.072, 5.073, -0.999], atol=1e-3)
    np.testing.assert_allclose(solution["R"][2:] / 1e3, [-4.294, -4.294, -5.073, 0, 0.706, -0.706], atol=1e-3)


def test_supported_dofs_do_not_move():
    _structure, _loads, solution = handout_solution()
    np.testing.assert_array_equal(solution["q"][2:], 0)


def test_extra_node_and_rods_still_balance_the_load():
    structure = default_structure()
    structure.add_node("E", 2.0, 0.0, "free")
    structure.add_rod(0, 4)
    structure.add_rod(1, 4)
    structure.add_rod(3, 4)
    loads = load_vector(structure, node=4, P=P, alpha=ALPHA)
    solution = solve_structure(structure, E, S, loads)
    assert solution["stable"]
    # Reactions plus applied loads balance in X and Y, and give no net moment about the origin
    total = solution["R"] + loads
    assert abs(total[0::2].sum()) < 1e-6 and abs(total[1::2].sum()) < 1e-6
    X, Y = structure.coordinates.T
    moment = (X * total[1::2] - Y * total[0::2]).sum()
    assert abs(moment) < 1e-6


def test_roller_fixes_one_direction_only():
    structure = default_structure()
    structure.supports[3] = "fix X only"    # D can slide along Y
    loads = load_vector(structure, node=0, P=P, alpha=ALPHA)
    solution = solve_structure(structure, E, S, loads)
    assert solution["stable"]
    assert solution["q"][6] == 0 and solution["q"][7] != 0
    assert solution["R"][7] == pytest.approx(0, abs=1e-6)


def test_structure_that_can_move_freely_is_reported_not_solved():
    structure = default_structure()
    structure.remove_rod(1)
    structure.remove_rod(1)    # only rod AB is left: A can swing about B
    loads = load_vector(structure, node=0, P=P, alpha=ALPHA)
    solution = solve_structure(structure, E, S, loads)
    assert not solution["stable"]
    assert "move freely" in solution["message"]


def test_removing_a_node_removes_its_rods_and_renumbers():
    structure = default_structure()
    structure.remove_node(1)    # B
    assert structure.names == ["A", "C", "D"]
    assert structure.rods.tolist() == [[0, 1], [0, 2]]


def test_zero_length_rod_is_rejected():
    structure = default_structure()
    with pytest.raises(ValueError):
        structure.add_rod(0, 0)


def test_sweep_matches_a_direct_solve_at_every_angle():
    structure, _loads, solution = handout_solution()
    angles = np.radians([0, 30, 135, 250])
    swept = forces_against_load_angle(structure, solution, E, S, P, node=0, load_angles=angles)
    for k, angle in enumerate(angles):
        direct = solve_structure(structure, E, S, load_vector(structure, 0, P, angle))["forces"]
        np.testing.assert_allclose(swept[:, k], direct, atol=1e-6)
