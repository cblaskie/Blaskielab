import tempfile
import unittest
from pathlib import Path
from puck import Store, authorized, decision_allowed, positive_id

class PuckTests(unittest.TestCase):
    def test_authorization(self):
        self.assertTrue(authorized(1, 2, 3, {1}, 2, 3))
        self.assertFalse(authorized(4, 2, 3, {1}, 2, 3))
        self.assertFalse(authorized(1, 5, 3, {1}, 2, 3))
        self.assertFalse(authorized(1, 2, 5, {1}, 2, 3))

    def test_decision_gate(self):
        for action in ("approve", "decline"):
            self.assertTrue(decision_allowed(True, 1, action))
            self.assertFalse(decision_allowed(False, 1, action))
            self.assertFalse(decision_allowed(True, 2, action))
            self.assertFalse(decision_allowed(True, 3, action))
        self.assertFalse(decision_allowed(True, 1, "delete"))

    def test_ids(self):
        self.assertEqual(positive_id("123"), 123)
        for value in ("", "0", "-1", "abc", "1/2"):
            with self.assertRaises(ValueError):
                positive_id(value)

    def test_persistence(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "test.db"
            store = Store(path)
            self.assertTrue(store.reserve(1))
            self.assertFalse(store.reserve(1))
            store.update(1, 123, 2, "456")
            store.db.close()
            store = Store(path)
            self.assertEqual(store.rows(), [(1, "123", 2, "456")])
            self.assertFalse(store.reserve(1))
            store.db.close()
