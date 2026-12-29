# blood_lab

`blood_lab` is the ground-up recreation of the Hero workstation tool (`lab`) in **Blood** (targeting Blood `0.0.26`).

## Specification Ebook

Before writing code, the full audit of Rust `hero_lab` (what to keep, redo, simplify, and drop) and the target architecture live in [docs/blood_lab_specs/](docs/blood_lab_specs/).

Build the ebook and PDF with `hero_doc_generator`:

```bash
hdocs check docs/blood_lab_specs
hdocs build docs/blood_lab_specs
```

## Status

`construction` — specification complete and awaiting design sign-off on open questions in [Chapter 7](docs/blood_lab_specs/07_open_questions.md).
