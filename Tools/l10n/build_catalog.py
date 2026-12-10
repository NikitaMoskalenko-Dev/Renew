#!/usr/bin/env python3
"""Builds Resources/Localizable.xcstrings from translations.py.

Run from the Renew folder:  python3 Tools/l10n/build_catalog.py
Then check the keys against the compiler:  python3 Tools/l10n/check_keys.py <DerivedData path>
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import translations as t  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Resources" / "Localizable.xcstrings"

PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:lld|@|#@\w+@)")


def placeholders(text):
    return sorted(re.sub(r"\d+\$", "", p) for p in PLACEHOLDER.findall(text))


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def plural_variations(lang, forms):
    if len(forms) == 3:  # one, few, many (pl, ru)
        one, few, many = forms
        cats = {"one": one, "few": few, "many": many, "other": many}
    else:
        one, other = forms
        cats = {"one": one, "other": other}
        if lang in ("fr", "es", "it", "pt-PT"):
            cats["many"] = other
    return {"plural": {name: unit(text) for name, text in cats.items()}}


def main():
    strings = {}
    problems = []

    for key in t.NOT_TRANSLATED:
        strings[key] = {"shouldTranslate": False}

    for key, values in t.SIMPLE.items():
        if len(values) != len(t.LANGS):
            problems.append(f"{key!r}: expected {len(t.LANGS)} translations, got {len(values)}")
            continue
        for lang, value in zip(t.LANGS, values):
            if placeholders(value) != placeholders(key):
                problems.append(f"{key!r} [{lang}]: placeholders differ: {placeholders(value)} vs {placeholders(key)}")
        strings[key] = {
            "extractionState": "manual",
            "localizations": {lang: unit(v) for lang, v in zip(t.LANGS, values)},
        }

    for key, per_lang in t.PLURAL.items():
        for lang in ["en"] + t.LANGS:
            if lang not in per_lang:
                problems.append(f"{key!r}: missing {lang}")
                continue
            for form in per_lang[lang]:
                if placeholders(form) != ["%lld"]:
                    problems.append(f"{key!r} [{lang}]: plural form needs exactly one %lld: {form!r}")
        strings[key] = {
            "extractionState": "manual",
            "localizations": {lang: {"variations": plural_variations(lang, forms)} for lang, forms in per_lang.items()},
        }

    for key, per_lang in t.SUBSTITUTED.items():
        localizations = {}
        for lang in ["en"] + t.LANGS:
            if lang not in per_lang:
                problems.append(f"{key!r}: missing {lang}")
                continue
            sentence, forms = per_lang[lang]
            if placeholders(sentence).count("%@") != 1 or "%#@days@" not in sentence:
                problems.append(f"{key!r} [{lang}]: sentence needs one %@ and %#@days@: {sentence!r}")
            localizations[lang] = {
                **unit(sentence),
                "substitutions": {
                    "days": {
                        "argNum": 2,
                        "formatSpecifier": "lld",
                        "variations": plural_variations(lang, forms),
                    }
                },
            }
        strings[key] = {"extractionState": "manual", "localizations": localizations}

    if problems:
        print("\n".join(problems))
        sys.exit(1)

    catalog = {"sourceLanguage": "en", "strings": dict(sorted(strings.items())), "version": "1.0"}
    OUT.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, sort_keys=False) + "\n", encoding="utf-8")
    print(f"wrote {OUT} with {len(strings)} keys and {len(t.LANGS) + 1} languages")


if __name__ == "__main__":
    main()
