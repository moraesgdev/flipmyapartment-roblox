"""Registry of every furniture builder, by catalog id (one module per style)."""

from __future__ import annotations

import importlib

STYLE_MODULES = ("models_modern", "models_gamer", "models_rustic", "models_minimalist", "models_luxury", "models_cozy")

MODELS = {}
for _name in STYLE_MODULES:
    try:
        _module = importlib.import_module(f"{__package__}.{_name}")
    except ModuleNotFoundError as error:
        if error.name != f"{__package__}.{_name}":
            raise
        continue
    MODELS.update(_module.MODELS)
