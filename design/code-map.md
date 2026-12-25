# Code map

Which Swift file draws which component of the Figma file `LahLIw3nnbtC8IWQJEDCnA`.
`tools/check_snapshots.py` checks that every file named here exists. Where Figma and
`design-system.md` differ, the code follows `design-system.md`.

| Figma component | Node | Design system | Swift file |
|---|---|---|---|
| Button, Style=Primary | 13:66 | 6.1 | `App/DesignSystem/Components/PrimaryButton.swift` |
| Button, Style=Secondary and Destructive | 13:66 | 6.2 | `App/DesignSystem/Components/SecondaryButton.swift` |
| Quiet Link | 17:142 | 6.3 | `App/DesignSystem/Components/QuietLink.swift` |
| — (the heading text of each screen) | — | 6.4 | `App/DesignSystem/Components/SentenceHeading.swift` |
| Sheet, its header | 43:189 | 3.1, 4.3 | `App/DesignSystem/Components/SheetHeader.swift` |
| — (the page of a sheet) | — | 6.19 | `App/DesignSystem/Components/SheetPage.swift` |
| Icon Row | 14:119 | 6.5 | `App/DesignSystem/Components/IconRow.swift` |
| Option Row | 14:108 | 6.6 | `App/DesignSystem/Components/OptionRow.swift` |
| Card, Style=Default | 14:154 | 6.7 | `App/DesignSystem/Components/Card.swift` |
| Settings Row | 14:220 | 6.23 | `App/DesignSystem/Components/SettingsRow.swift` |
| Empty State | 14:221 | 6.22 | `App/DesignSystem/Components/EmptyState.swift` |
| Nav Bar, Style=Title | 16:131 | 3.1, 4 | `App/DesignSystem/Components/ScreenScaffold.swift` |
| Source Quote | 13:109 | 6.9 | `App/DesignSystem/Components/SourceQuote.swift` |
| Deadline Banner | 13:150 | 6.8 | `App/DesignSystem/Components/DeadlineBanner.swift` |
| Confidence Badge | 13:79 | 6.10 | `App/DesignSystem/Components/ConfidenceBadge.swift` |
| Original Text Panel, with its chips and page markers | 31:179 | 6.13, 6.14, 6.15 | `App/DesignSystem/Components/LetterText.swift` |
| Original Text Pill | 14:120 | 6.14 | `App/DesignSystem/Components/LetterTextPill.swift` |
| Readback Row | 14:139 | 6.7, 6.10 | `App/DesignSystem/Components/ReadBackRow.swift` |
| Contact Block | 14:187 | 6.16 | `App/DesignSystem/Components/ContactBlock.swift` |
| Official Link Row | 14:188 | 6.17 | `App/DesignSystem/Components/LinkRow.swift` |
| AI Disclosure | 14:63 | 6.11 | `App/DesignSystem/Components/DisclosureLine.swift` |
| Language Switcher | 14:97 | 6.12 | `App/DesignSystem/Components/LanguageSwitcher.swift` |
| Progress Bar | 16:132 | 6.18 | `App/DesignSystem/Components/SendProgress.swift` |
| Error Card | 43:200 | 6.19 | `App/DesignSystem/Components/ErrorCard.swift` |
| History Row | 72:2715 | 6.7, 6.10 | `App/Screens/History/HistoryView.swift` |
| Thumbnail | 72:2707 | 6.21 | `App/DesignSystem/Components/ThumbnailStrip.swift` |
| Understanding Prompt | 70:2723 | 6.24 | `App/DesignSystem/Components/UnderstandingPrompt.swift` |
