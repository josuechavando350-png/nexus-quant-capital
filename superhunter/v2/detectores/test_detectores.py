#!/usr/bin/env python3
"""Pruebas de los detectores con casos sintéticos (fixture/src/Casos.sol). Requiere forge."""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
sys.path.insert(0, str(AQUI))
import solast  # noqa: E402
import detectores  # noqa: E402


class Detectores(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = Path(tempfile.mkdtemp())
        shutil.copytree(AQUI / "fixture", cls.tmp / "p", ignore=shutil.ignore_patterns("out", "cache"))
        subprocess.run(["forge", "build", "--ast"], cwd=cls.tmp / "p", check=True, capture_output=True)
        ix = solast.Indice(cls.tmp / "p")
        cls.res = detectores.Detector(ix).correr()

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def contratos(self, det):
        return {h["contrato"] for h in self.res if h.get("detector") == det}

    def test_sin_errores(self):
        self.assertEqual([h for h in self.res if "error" in h], [])

    def test_fondos_ajenos(self):
        self.assertEqual(self.contratos("fondos_ajenos"), {"MalVault"})

    def test_llamada_arbitraria(self):
        self.assertEqual(self.contratos("llamada_arbitraria"), {"MalPuente"})

    def test_retorno_ignorado(self):
        self.assertEqual(self.contratos("retorno_ignorado"), {"MalAprobar"})

    def test_tabla_entradas(self):
        detalles = " ".join(h["detalle"] for h in self.res if h.get("detector") == "tabla_entradas")
        self.assertIn("MalComposer.compose", detalles)
        self.assertIn("restricted", detalles)

    def test_ajuste_en_vuelo(self):
        self.assertIn("MalLoteria", self.contratos("ajuste_en_vuelo"))

    def test_ajuste_trabable(self):
        self.assertIn("MalPool", self.contratos("ajuste_trabable"))


if __name__ == "__main__":
    unittest.main()
