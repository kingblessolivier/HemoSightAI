"""One shared Predictor per server process: the model is loaded once, on first use."""
import threading

from hemosight.inference import Predictor

_lock = threading.Lock()
_predictor = None


def get_predictor() -> Predictor:
    global _predictor
    if _predictor is None:
        with _lock:
            if _predictor is None:
                _predictor = Predictor()
    return _predictor
