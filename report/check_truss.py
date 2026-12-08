"""Independent check of the three-rod truss: stiffness method vs force method."""
import numpy as np

L, theta, E, S, P, alpha = 1.0, np.pi/4, 210e9, 1e-4, 10e3, np.pi/6
Fx, Fy = P*np.cos(alpha), P*np.sin(alpha)

# Stiffness method: reduced 2x2 system for the DOFs of A
k = E*S/L
K_red = k*np.diag([1 + 2*np.cos(theta)**3, 2*np.cos(theta)*np.sin(theta)**2])
uA, vA = np.linalg.solve(K_red, [Fx, Fy])
c = np.array([-np.cos(theta), -1.0, -np.cos(theta)])        # direction cosines of rods 1-3 (A -> support)
s = np.array([-np.sin(theta),  0.0,  np.sin(theta)])
Ls = np.array([L/np.cos(theta), L, L/np.cos(theta)])
N_stiff = E*S/Ls * -(c*uA + s*vA)

# Force method (theta = 45 deg): redundant N2 from minimum complementary energy
N2 = (2 - np.sqrt(2))*Fx
N_force = np.array([(Fx - N2 + Fy)/np.sqrt(2), N2, (Fx - N2 - Fy)/np.sqrt(2)])

print(f"K_red = {np.round(K_red/1e6, 2).tolist()} MN/m")
print(f"u_A = {uA*1e3:.4f} mm, v_A = {vA*1e3:.4f} mm")
print("N stiffness (kN):", np.round(N_stiff/1e3, 3))
print("N force     (kN):", np.round(N_force/1e3, 3))
print("max |difference| (N):", f"{np.max(np.abs(N_stiff - N_force)):.1e}")
R = N_stiff[:, None]*np.column_stack([c, s])                 # reaction at each support = N e
print("sum F + R (N):", np.round([Fx + R[:, 0].sum(), Fy + R[:, 1].sum()], 6))
