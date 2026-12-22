<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How to use SRCL-1.3 in your own project

**Adoption kit | For review only | 22 December 2026**

Use these examples to identify the specific material you have authority to license. Preserve prior grants and required notices.

## Start with three files

1. **LICENSE** holds the complete, unchanged text of the adopted edition. Keep project names, authors, endorsements, company addresses and local policies outside it. Identify the exact edition.
2. **NOTICE** identifies the project, release, rights holders, included paths and exclusions. Keep all applicable upstream notices. An individual, co-operative, company, research group or community can maintain a project. A collective name does not establish ownership. Where a group has no legal personality, identify the actual holders or authorized representatives.
3. **CORE-RUNTIME**, if applicable, identifies execution code precisely. Without a schedule, Section 11(b) supplies a functional test. A paper, benchmark corpus or library without an execution runtime can say so in its notice. No foundation, public registry, fee or contribution assignment is required.

An optional governance document can explain who accepts patches and how to replace maintainers. [COMMUNITY.md](COMMUNITY.md) describes one process for the license itself. It is separate from the legal terms.

## NOTICE template

Replace the bracketed fields, delete unused lines and preserve required upstream credits. The designation below applies only when issued by someone with authority.

```text
[Project name] | [release identifier and date]
Copyright (c) [year or years] [actual owner]
[Repeat for other rights holders or point to accurate per-file notices.]

[Rights holder or authorized representative] makes [covered material]
in this release available under the Sovereign Resource Commons License
1.3 (SRCL-1.3). The full terms accompany this release in LICENSE.
License identifier: LicenseRef-SRCL-1.3
Project contact for notices: [public address or durable contact channel]
Release and verification notices: [stable public location]
Core Runtime schedule: [path and revision, if any]
Separate terms and required credits: [paths, terms, notices and locations]
Marks and attribution: [actual names and applicable credits]
Earlier grants and separately licensed material retain their own terms.
```

For a file with one licensing regime, an optional header is shown below. A custom LicenseRef is a local identifier. Include its full text and a mapping wherever your compliance tooling needs one.

```text
Copyright (c) [year] [rights holder]
SPDX-License-Identifier: LicenseRef-SRCL-1.3
```

For material owned by Drake Stapleton, the owner line could read `Copyright (c) 2026 Drake Stapleton` if the date and ownership are accurate. Each other project uses its own details. Keep acknowledgments about tools or collaborators in a separate file. Preserve accurate human authorship records and any required disclosures.

## Core Runtime schedule example

This fictional example maps the whole designated execution component and a single routine in a mixed file. Use a stable release tag or an external manifest identifying the relevant immutable source tree. Do not require a file to contain its own commit hash.

```text
Project: Orchard
Release: orchard-2.0.0
Schedule: exhaustive for this release under Section 11(b)
runtime/allocator.src          entire file
runtime/scheduler.src          entire file
targets/device.src             execute_queue routine only
```

If a vendor independently writes a device driver against the interface, it keeps the driver private. If it modifies the listed scheduler and deploys that build as a paid API, it publishes the affected runtime changes and reconstruction instructions within 30 Days. Moving the scheduler to a new directory does not change the result.

## Community fork example

The Orchard maintainers can publish a fork called Grove, supply a new contact and elect their own stewards. They keep Orchard's credits, license and applicable reservation notices, mark edits and identify the inherited release. Grove may identify new owners for original additions. It cannot present inherited code as owned by the Grove team. A new schedule cannot erase inherited coverage or a release already due.

## Optional direct agreement

For a separately negotiated service, hosted training arrangement or direct delivery where additional contract promises matter, counsel can adapt the following acceptance text. Present the full terms and actual exchange before an unchecked affirmative control or signature. Give the person a copy and a way to decline. Record the parties, authority, release, agreed exchange, exact terms, affirmative action and time with appropriate privacy limits.

> I act for [myself or named entity] and have authority to enter this agreement with [identified Licensor]. In exchange for [specified consideration] covering [identified release], I agree to the contractual obligations in Section 10(c) of the attached SRCL-1.3 [version and digest], including applicable release, verification and preservation duties. I have had the opportunity to read and save these terms.

Do not require assent, authentication or a new agreement to download a mandatory Public Release. Keep an ungated copy available. Do not assume a mirror visitor, automated crawler or downstream recipient agreed.

## Before publishing

- Check authority for each component and each previously accepted contribution. Preserve third-party licenses and old grants. Record separate grants where needed.
- Use the exact release text and the correct scope in source archives, package metadata and citations. Preserve supported machine-readable reservations on covered resources. Test the actual responses, mirrors and download locations.
- For a training release, include participant names, dates, covered inputs, selected option, direct links, file sizes and hashes, terms, reconstruction steps and verification results. Identify upstream files separately. Notify the relevant project contacts. Keep the public archive accessible.
- Describe the terms as source-available with runtime and training reciprocity. Avoid implying OSI approval, compatibility with any particular upstream model license or permission to redistribute material you do not control.
