import unittest

from validate_asset_audit import parse_table, validate_document, validate_rows


class AssetAuditValidationTests(unittest.TestCase):
    def test_valid_rows_pass(self) -> None:
        text = """
| Asset ID | Path | Type | Source | Author | License | Redistribution | Commercial Use | Status | Include In Repo | Include In Release | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | assets/a.png | skin | original | me | MIT | yes | yes | release_allowed | yes | yes | ok |
"""
        rows = parse_table(text)

        self.assertEqual(validate_rows(rows), [])

    def test_release_asset_requires_clear_license(self) -> None:
        text = """
| Asset ID | Path | Type | Source | Author | License | Redistribution | Commercial Use | Status | Include In Repo | Include In Release | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | assets/a.png | skin | unknown | unknown | unknown | unknown | unknown | release_allowed | yes | yes | bad |
"""
        rows = parse_table(text)
        errors = validate_rows(rows)

        self.assertTrue(any("clear license" in error for error in errors))

    def test_generated_asset_audit_keeps_release_requirements(self) -> None:
        row = dict(zip(
            ["Asset ID", "Path", "Type", "Source", "Author", "License", "Redistribution",
             "Commercial Use", "Status", "Include In Repo", "Include In Release", "Notes"],
            ["font", "assets/fonts/font.ttf", "font", "upstream", "author", "SIL-OFL-1.1",
             "yes", "yes", "release_allowed", "yes", "yes", "license bundled"],
        ))
        self.assertEqual(validate_rows([row]), [])
        row.update({"License": "Project output rights (see below)", "Type": "skin"})
        self.assertTrue(validate_rows([row]))
        row.update({"Source": "OpenAI ImageGen, original text prompt",
                    "Notes": "Source PNG SHA-256: " + "a" * 64})
        self.assertEqual(validate_rows([row]), [])
        row.update({"Source": "OpenAI Sound, original text prompt", "Type": "sfx",
                    "Notes": "WAV SHA-256: " + "b" * 64})
        self.assertEqual(validate_rows([row]), [])
        self.assertTrue(validate_rows([{**row, "Notes": "unverified"}]))
        self.assertTrue(validate_rows([{**row, "Type": "skin"}]))
        row["Commercial Use"] = "not verified"
        self.assertTrue(validate_rows([row]))
        row.update({"Status": "local_reference", "Include In Repo": "no",
                    "Include In Release": "no"})
        self.assertEqual(validate_rows([row]), [])

    def test_bundled_song_scope(self) -> None:
        row = {"Asset ID": "block-party-beat-music", "Type": "music",
               "Path": "songs/block-party-beat/block-party-beat.ogg",
               "Author": "GDTaiko project", "Source": "OpenAI Sound, original instrumental",
               "Notes": "SHA-256 " + "a" * 64, "License": "Project output rights (see below)",
               "Redistribution": "yes", "Commercial Use": "yes", "Status": "release_allowed",
               "Include In Repo": "yes", "Include In Release": "yes"}
        self.assertEqual(validate_rows([row]), [])
        for change in ({"Path": "songs/other/other.ogg"}, {"Type": "cover"},
                       {"Author": "unknown"}, {"Notes": "missing digest"}):
            self.assertTrue(validate_rows([{**row, **change}]))

    def test_duplicate_asset_ids_are_rejected(self) -> None:
        text = """
| Asset ID | Path | Type | Source | Author | License | Redistribution | Commercial Use | Status | Include In Repo | Include In Release | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | assets/a.png | skin | original | me | MIT | yes | yes | release_allowed | yes | yes | ok |
| a | assets/b.png | skin | original | me | MIT | yes | yes | release_allowed | yes | yes | duplicate |
"""
        rows = parse_table(text)
        errors = validate_rows(rows)

        self.assertTrue(any("duplicate asset id a" in error for error in errors))

    def test_missing_header_table_without_rows_is_rejected(self) -> None:
        text = """
| Asset ID | Path | Type |
| --- | --- | --- |
"""
        errors = validate_document(text)

        self.assertTrue(any("missing header License" in error for error in errors))

    def test_malformed_row_width_is_rejected(self) -> None:
        text = """
| Asset ID | Path | Type | Source | Author | License | Redistribution | Commercial Use | Status | Include In Repo | Include In Release | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | assets/a.png | skin | original | me | MIT | yes | yes | release_allowed | yes | yes | bad | extra |
"""
        errors = validate_document(text)

        self.assertTrue(any("expected 12 columns" in error for error in errors))

    def test_release_inclusion_requires_release_allowed_status(self) -> None:
        text = """
| Asset ID | Path | Type | Source | Author | License | Redistribution | Commercial Use | Status | Include In Repo | Include In Release | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | assets/a.png | skin | original | me | MIT | yes | yes | repo_allowed | yes | yes | bad |
"""
        errors = validate_document(text)

        self.assertTrue(any("release inclusion requires status=release_allowed" in error for error in errors))

    def test_blocked_asset_cannot_be_included(self) -> None:
        text = """
| Asset ID | Path | Type | Source | Author | License | Redistribution | Commercial Use | Status | Include In Repo | Include In Release | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | assets/a.png | skin | original | me | MIT | yes | yes | blocked | yes | no | bad |
"""
        errors = validate_document(text)

        self.assertTrue(any("blocked asset cannot be included" in error for error in errors))


if __name__ == "__main__":
    unittest.main()
