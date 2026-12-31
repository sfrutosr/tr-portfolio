#!/bin/bash
cd "$(dirname "$0")"
.venv/bin/python actualizar_precios.py
open index.html
