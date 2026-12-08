# docs/_agents

Source for the agent docs bundle, not for the site. `blocks/` holds the
templates of the managed `AGENTS.md` block that `beak agents` writes, one per
project shape. `tool/build_agent_docs.dart` copies them into
`packages/beak_core/doc/agent-docs` and checks them. `mkdocs.yml` excludes this
directory, so nothing here is published on the site.
