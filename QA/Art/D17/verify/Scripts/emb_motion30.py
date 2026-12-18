"""Embassy hinge interpolation against fractional, 1-based Bay28 camera samples."""
import numpy as np

# The approach to each of four successive thresholds stays in motion.
# Left-hand leaf as seen on approach is even, right-hand leaf odd.
# (start, end, degrees). Independent starts avoid simultaneous clicks at the centre.
OPEN = (
    (5119.25, 5141.25, 85.0), (5120.50, 5142.25, -84.0),
    (5176.50, 5195.50, 80.0), (5177.50, 5196.25, -81.0),
    (5196.25, 5211.60, 84.0), (5197.00, 5212.10, -83.0),
    (5248.25, 5266.50, 83.0), (5249.25, 5267.50, -82.0),
)


def angles(clock):
    """Return radians around local +Z, offset from each leaf's closed pose."""
    start, stop, degrees = np.asarray(OPEN, dtype=np.float64).T
    t = np.clip((np.asarray(clock, dtype=np.float64).reshape(-1, 1) - start) /
                (stop - start), 0.0, 1.0)
    # Continuous velocity at the stops. The brief lead is about one old frame.
    return (np.deg2rad(degrees) * t * t * (3 - 2*t)).astype('<f4')
