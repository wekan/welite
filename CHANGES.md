# ChangeLog

- A shared macOS WebKit regression verifies that the right arrow widens card details and the left arrow narrows them in the Arabic interface. The personal width is saved on both Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/31863dd90b21ee1407f9b17206008f816f9039d5).

- A shared macOS WebKit regression verifies that a member’s saved card details width leaves another member on the site default, even on the same board. The administrator and personal width tests passed on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/a07b13eae23ed9545f3b9316f2f54991f9343287).

- A shared macOS WebKit regression verifies that a saved personal card width fits a narrow viewport and returns to the saved width when the viewport widens on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/b1747cd81dcd01bcb6e0d0f8abf40af1aa27bc47).

- The focused card details resize control responds to the left and right arrow keys and saves the personal width. The shared macOS WebKit test passed on both apps and verifies the keyboard edit and reset. [Change](https://github.com/wekan/welite/commit/ef76eed4f0662bd3fbb6b2e8783f256ee345c67a). [Shared test](https://github.com/wekan/weddy/commit/95e828e709c236c2907443a02763b9248669d7dd).

- Signed-in users can resize card details and carry that width to other cards. Reset width returns to the site default. The shared drag, persistence and reset test passed in macOS WebKit on both apps. [Change](https://github.com/wekan/welite/commit/77ce7b5144b7e1729d1b56dfb7e8922565458572). [Shared test](https://github.com/wekan/weddy/commit/2ea05b7a6ffcb7d96cf398ee0e2a110af4452d9c).

- Site administrators can set or clear the default card details width in Appearance. The shared macOS WebKit test passed on both apps and measured a 780-pixel panel at 65 percent of a 1,200-pixel viewport. It also verified validation and administrator permissions. [Change](https://github.com/wekan/welite/commit/09e64dd93cae7c15cf73ebc030874f7441e6387f). [Shared test](https://github.com/wekan/weddy/commit/e568644f7ba4b1ca7c426f94b2729e23f723d4ce).

- A shared macOS WebKit regression verifies that a British English viewer sees the regional comment hint when configured and falls back to the base English hint once the regional hint is cleared. [Shared test](https://github.com/wekan/weddy/commit/4c2738b3f764568542dfc77d25b66724ffb9618f).

- Admin Appearance can select and edit localized comment hints with JavaScript disabled. The shared regression passed in macOS WebKit on Weddy and WeLite, including loading existing Finnish text and preserving the default hint when saving. [Change](https://github.com/wekan/welite/commit/c801de0415aa40f0df7f5a7a6f9f583f294170e8). [Shared test](https://github.com/wekan/weddy/commit/c73647231fc300450386de4f30ccec333c143330).

- A shared macOS WebKit regression verifies that comment hint saves reject unknown languages, multiline text and values over 300 UTF-16 code units. Saving and clearing Finnish text preserves the default hint on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/9ac2f4cd0a5c5f49e29995a34184b165e530bab8).

- Admin Appearance keeps the selected comment hint language after saving or clearing its text. Both shared comment hint tests passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/019d6e5a319133afc3badd4300c238f11b589e63). [Shared tests](https://github.com/wekan/weddy/commit/46a8179fd4993f41d9930401384c604dfc2fdb89).

- Site administrators can save and clear localized comment editor hints in Admin Appearance. Both shared WebKit tests passed on Weddy and WeLite, including authorization and plain-text rendering. [Change](https://github.com/wekan/welite/commit/59192b9dcff22cd4438fe6fc715e161652803066). [Shared tests](https://github.com/wekan/weddy/commit/9fdd8caa3b296d84fba22502af1c312cb383cad6).

- Card comment editors display configured hints as plain text in the viewer’s language and associate the hint with the comment field. The shared regression passed in macOS WebKit on both apps. [Change](https://github.com/wekan/welite/commit/aae424752992afacea3510d6e97a39712bd7d1dc). [Shared test](https://github.com/wekan/weddy/commit/a537660ec9a480772040d8fd7a4e91e7609a0bd4).

- A shared macOS WebKit regression verifies that restoring a Scrum event from its creation row restores the event type, schedule, timebox and follow-up cards and records one restoration row on both apps. [Shared test](https://github.com/wekan/weddy/commit/6313543a79d2912e8458e67f230c6e8793116d60).

- Scrum History reports the number of follow-up cards added or removed on simple edits as well as replacements. The regression passed in macOS WebKit on both apps and verifies the first addition and its removal after undo. [Change](https://github.com/wekan/welite/commit/54922abaa869b97c572f7c122ffac1d000e6a766). [Shared test](https://github.com/wekan/weddy/commit/a041601848ea07c588ecd70cea23f08a480ce028).

- Scrum History reports additions and removals when an event edit replaces follow-up cards and changes the total at the same time. The shared regression passed in macOS WebKit on both apps and verifies the counts after the edit and undo. [Change](https://github.com/wekan/welite/commit/019a6275d375749a533a37837382184f5affa55c). [Shared test](https://github.com/wekan/weddy/commit/0664cfaecc22dfd42270aa8fa5a85914995c4566).

- Scrum History reports how many event follow-up cards were added and removed when the total stays the same. The same-count replacement regression passed in macOS WebKit on both apps. [Change](https://github.com/wekan/welite/commit/debb98370f8a9f60091057672706641d87cafe6e). [Shared test](https://github.com/wekan/weddy/commit/d073414b48c8d9012b50e064c4e8ed88db7437a4).

- Scrum History shows the follow-up card count for events. The shared regression passed in macOS WebKit on both apps and verifies the count after adding a follow-up card and undoing the edit. [Change](https://github.com/wekan/welite/commit/ed628f1c777acab3eb5e05ed6359b3b0a464cb37). [Shared test](https://github.com/wekan/weddy/commit/385fe48cd90c43e652deb86dce4ed4afbe84dc9f).

- Scrum History shows when a sprint was started, closed or cancelled. Shared macOS WebKit tests on both apps verify those timestamps and their removal after undoing a close or cancellation. [Change](https://github.com/wekan/welite/commit/d316d592527fd99a4ea33a739969dac8e4f61b32). [Shared test](https://github.com/wekan/weddy/commit/b8f06bf432c0d1621699abd82ab17a2d5d6a550b).

- Shared macOS WebKit coverage verifies that Scrum History shows both event types when a named event changes from Sprint Review to Sprint Planning and shows the reverse transition after undo. [Shared test](https://github.com/wekan/weddy/commit/386d32c36404825aed363427df33902baaff0ce2).

- Scrum History shows the previous and new sprint capacity and estimate unit. The shared regression verifies changing 0 points to 12.5 hours and reversing the edit. All six shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/f77ec3010b48f37d3b85727c845609c01d03c336). [Shared test](https://github.com/wekan/weddy/commit/16990e1518e1bca1628112dbf96ec3b11f31f00c).

- Scrum History shows planned sprint and release dates and the release timestamp. The shared regression verifies setting sprint dates, undoing the edit and displaying the release timestamp. All six shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/db7b8360ea9b37b4936e6080309851626648f8be). [Shared test](https://github.com/wekan/weddy/commit/4bc023a2df09e4a7832cb4f25b7087d0862eb7e5).

- Scrum History shows the previous and new event times after rescheduling using the existing History date format. The shared regression verifies rescheduling and undo. All six shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/80fb9d144728226e7c6a570fe3dfee6d2da9fdd4). [Shared test](https://github.com/wekan/weddy/commit/964960d1a3d67f39eb90c324bfb71fca04b0cdca).

- Scrum History includes event timeboxes and shows the previous and new durations. The shared regression verifies changing a zero-minute timebox to 25 minutes and undoing the edit. All six shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/b597454734d876d0f12b9411d539144c4853903c). [Shared test](https://github.com/wekan/weddy/commit/71379acbd46a0bf7828558dda2bde20962b503e3).

- Scrum History shows why a sprint was cancelled and records the reason being cleared when the cancellation is undone. All five shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/3ecda78ccff056ec422bdb7788fd85da011e1907). [Shared test](https://github.com/wekan/weddy/commit/b166806dce2d89374d4d2b17b40e06d1489b8c9d).

- Scrum History includes planning goals and shows the previous and new text when a goal changes. The shared regression verifies editing a sprint goal and undoing the edit. Four shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/43e97dd5d56e219976974ddb33b0faf3fe950c7c). [Shared test](https://github.com/wekan/weddy/commit/a00dffb4b95a7b59696dc3e722c52758600221d8).

- Scrum History includes release and event notes and shows both values when notes change. The shared regression verifies adding release notes and clearing them through undo. Four shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/36d76dc5118f84dbd3977ee28b6e41d9b6e1305a). [Shared test](https://github.com/wekan/weddy/commit/e5b56664d892dd5165b6b85ae6f0950d470210b4).

- Scrum History shows the previous and new names for renamed planning records. The shared regression verifies a release rename and the reverse transition after undo. Four shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/820b58ef7ea7661c315a2c47370f36adde477d13). [Shared test](https://github.com/wekan/weddy/commit/4e9814ae6cc64ee2618c51e56adcbf26458988ae).

- Scrum History shows the previous and new translated status on planning records when the status changes. The shared test verifies Planned → Released and the reverse transition after undo. Four shared Scrum History cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/82f935f3251d8c93dd939aab2f8ef1f933c36042). [Shared test](https://github.com/wekan/weddy/commit/bd65c23d7e9e4a733483c106fcca41eb8dd669f6).

- Scrum History uses translated sprint and release status labels. Four shared Scrum History cases passed in macOS WebKit on each app, including the planned sprint and released version labels. [Change](https://github.com/wekan/welite/commit/0d8d8d572cf4888d062e2cbcc15c4199bbaf55f2). [Shared test](https://github.com/wekan/weddy/commit/a79580620f72409ab2bd757d70d8a365b0c07b10).

- Scrum History includes the translated event type alongside a custom event name, including on removal rows. It shows the label once when the event name matches it. Three shared cases passed in macOS WebKit on each app. [Change](https://github.com/wekan/welite/commit/8324069494de3e08806f3d2446597d00727235c0). [Shared test](https://github.com/wekan/weddy/commit/6799cc3a53f9c506e808c4983073c8e3b4e7078d).

- Scrum History uses the translated event type for unnamed events, including the removal row created by undo. The shared regression passed in macOS WebKit on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/e88e81e1535506acf86c16d054a7731f9f832e71). [Shared test](https://github.com/wekan/weddy/commit/aed79f9b8e20fd8a2b189db2cde053ef6a835c4e).

- Scrum History retains the release name on the removal row after undo and after redo restores the release. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/d439d50fca3362fa912929329a10ef95d5594e2f).

- Plane imports preserve the Scrum selection through the member mapping step. The shared WebKit test passed on Weddy and WeLite with Scrum cleared and the original Cycle field retained. [Weddy change](https://github.com/wekan/caddy-wekan-plugin/commit/c2349e91228d96df371d272b8b55fcfcd2d689f2). [Shared test](https://github.com/wekan/weddy/commit/87a315eb69a957af1bc0daceffd6673168d568e5).

- Plane imports assign an issue with one distinct cycle to a Scrum sprint when Scrum is selected. Issues with several cycles retain the full Cycle field. Three Plane import tests passed in macOS WebKit on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/0b1ff9b4c853244c40ccf7b3f9aee32ce4f7a0b4). [Tests](https://github.com/wekan/weddy/commit/bf73b8d5f672a4ddb3accc578948216077c67575). The ZIP test verifies that JSON and CSV projects in the same archive share one sprint for the same cycle name. [ZIP test](https://github.com/wekan/weddy/commit/40fa53ca4fce3222b39aa7dc5290fe46f0408d16). Shared WebKit tests verify that plain names and named cycle objects resolve to the same sprint and invalid entries are skipped. [Weddy change](https://github.com/wekan/caddy-wekan-plugin/commit/8d6e18cc02529a94d5065dc708ad402f2f21e17f). [Shared test](https://github.com/wekan/weddy/commit/bed0a0cf9294bc28f99555efc251b28d9197c65d).

- Trello JSON and ZIP import can omit Scrum planning while preserving ordinary card notes. Both shared WebKit tests passed on Weddy and WeLite with Scrum selected and cleared. [Change](https://github.com/wekan/welite/commit/d181848bf12529e4415c80e7e7a9f458fa8e9f24). [Tests](https://github.com/wekan/weddy/commit/efa2e9834522628f1425231fda2fc30dc13e156c).

- Trello JSON and ZIP reimport restores sprint assignments and release order while preserving ordinary card notes. Both shared WebKit round-trip tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/9074ef892c3f40979c9941fffe8bfea6f9eec903). [Tests](https://github.com/wekan/weddy/commit/cd667586f3f00e2146326ac0d2a95b3cbe7e1ccb).

- Trello JSON and ZIP exports include sprint names and ordered release names in card notes when Scrum is selected. Four WebKit tests passed on Weddy and WeLite, covering field selection and omission of cancelled releases. [Change](https://github.com/wekan/welite/commit/7c4b68f84679c36830262038c61afb6dffca7e10). [Tests](https://github.com/wekan/weddy/commit/f10c26022523c8c5e108021661c7f4c18f2d91dd).

- GitHub, Gitea and Forgejo issue JSON preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Six selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/9104fa453053e49519493bb5114e7e4409828ab0). [Tests](https://github.com/wekan/weddy/commit/da102c5a2f28feb74f07571cfe7b05a8cc8c0aea).

- Vikunja ZIP preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/81cac8102cb1bd99855e853383c29cd92c53626e). [Tests](https://github.com/wekan/weddy/commit/7a2a043e82e5b1899c44a5c1da731f4cd78e0a84).

- Nextcloud Deck JSON preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Three selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/ea2a93347c1d1714ebd2f87890c427a9c94f695c). [Tests](https://github.com/wekan/weddy/commit/7111aa69fcd0dbb48bb9b0a2f953d2b84a4549de).

- Kanboard JSON preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/6cd4fc00c3b5a5a2713a35f627ee8763d649a012). [Tests](https://github.com/wekan/weddy/commit/1015f1933b3abc903ac05f217a9f03f1a6c3316f).

- Tasks.org JSON preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Three selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/8d4390cc8710ae0d2852aa5e8d931dec20b38744). [Tests](https://github.com/wekan/weddy/commit/e0b792428983dbbfd15ad0341f272ce20670fae1).

- Super Productivity JSON preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Three selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/a7b2f085785dd3e2438700b7211e04b807b6f10a). [Tests](https://github.com/wekan/weddy/commit/a86e29ed8ac281e4ad010899331243123340a34d).

- Zenkit JSON preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/329d3efea8de1efd1fde0e60f443cefaa1ebc424). [Tests](https://github.com/wekan/weddy/commit/74b7b88ee0ecf1afba89512b115e4af631cdb7f8).

- Focalboard JSONL preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Three selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/a7992073a5390773c199196359eaa5fd218c963f). [Tests](https://github.com/wekan/weddy/commit/d383b8d6975e6dd7912314de079a1f64f6506ecc).

- Notion CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/989f538110e60f41eea6453e553a4be810f04729). [Tests](https://github.com/wekan/weddy/commit/3264f25e5205830d9ab4b9847ee1ce85f819881c).

- TickTick CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Three selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/9aa7cca838ca3dcd9b10d29e6422c63e6ac000f4). [Tests](https://github.com/wekan/weddy/commit/dbef9c28eeac147223a8a671e89e9b4cdda22ae0).

- ClickUp CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/9ac8f0c2d5b7154b760df9697b581b1dc17e8902). [Tests](https://github.com/wekan/weddy/commit/69712091a031bb9b70280500cac295b4cff18cbf).

- Redmine CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/cff283971e755c66de47b7611d37b0680092e204). [Tests](https://github.com/wekan/weddy/commit/4eb04ecc5c34535b149e2d853da44c00add692e3).

- Quire CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/4e4b044c2e62e071777db7281f2aadbfe8b1f831). [Tests](https://github.com/wekan/weddy/commit/38fc1c9c8267d135d16a4c793c368d0a7a763b0b).

- MeisterTask CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/ff92014bb5133609d596a441a1ae11822e9307f4). [Tests](https://github.com/wekan/weddy/commit/115b26c312c58bfebf4645f50525a268afeabbe3).

- Todoist CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/baaa073d19f932ff994bc95252871d5510e27f72). [Tests](https://github.com/wekan/weddy/commit/9c935fca1c84017ae1e965be8b279e898bb1eb06).

- Azure DevOps CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/139424b283467700b825835b93fd4123f32d62fa). [Tests](https://github.com/wekan/weddy/commit/b6abbd8007ea003a86747de8dfdada8df6dd45b5).

- Microsoft Lists CSV preserves sprint assignments, release order, and ordinary card notes through export and reimport. The import form can omit Scrum. Both selected WebKit tests passed on Weddy and WeLite. [Change](https://github.com/wekan/welite/commit/80c1eae6fddb62806ee900788d9d87e8fb247e2c). [Tests](https://github.com/wekan/weddy/commit/a3a3d2c9fca96283968b52263760ae6fea0c6c52).

- The standalone SQLite HTTP suite verifies that Markdown exports preserve release assignment order, deduplicate releases, and omit cancelled releases and releases from other boards. Selecting Description alone omits release assignments. [Test](https://github.com/wekan/welite/commit/741f36a5e47a2ec1b2065794a7a5cf0f02c0eb68).

- Standalone SQLite exports can load sprint and release names for formats that include Scrum assignments in notes. The native HTTP suite verified that an imported sprint appears in Markdown when Scrum is selected and is omitted when only Description is selected. [Change](https://github.com/wekan/welite/commit/b9c01ce81ab459782db962912aa25d464c1530af).

- Workbook imports recognize Scrum markers with CRLF line endings and preserve the line breaks between ordinary notes. Five shared WebKit tests passed on WeLite. [Tests](https://github.com/wekan/weddy/commit/691a89f6cba5a17b377c40e42d03e46a0749882e).

- monday.com, Teamwork.com, Businessmap, Microsoft Planner and Wrike workbook imports restore sprint assignments and ordered release assignments while preserving ordinary card notes. The import form can omit Scrum. All five shared macOS WebKit round-trip tests passed on each app. [Change](https://github.com/wekan/welite/commit/2ed860a5775d48ceb2809d7825f76ace23b0e024). [Tests](https://github.com/wekan/weddy/commit/b26e72dacd9a4ef8b68b16396dd4f7962000dedf).

- monday.com, Teamwork.com, Businessmap, Microsoft Planner and Wrike workbook exports include sprint names and ordered release names in card descriptions when Scrum is selected. Ten macOS WebKit tests passed on each app and verified independent field selection and omission of cancelled releases. [Change](https://github.com/wekan/welite/commit/003924f0fbc986b83f2521cd801bf9228b478a3a). [Tests](https://github.com/wekan/weddy/commit/cc2584598b17e381b4e6f50e6cbc2476420c0a9d).

- Taskwarrior exports and imports preserve planned Scrum assignments, release order, and ordinary card notes. The import form can omit Scrum. Five macOS WebKit tests passed on each app, including a release-only import that enabled Scrum without creating a sprint. [Release-only test](https://github.com/wekan/weddy/commit/0cf465e3f4244eebb37d12fa217fba1251865ee0). [Change](https://github.com/wekan/welite/commit/47af6a719f50862181a706c90643e409f1b8b0c4). [Tests](https://github.com/wekan/weddy/commit/392fc22312755ab967335aa6134246a38c40a246).

- Kanri exports and imports preserve planned Scrum assignments, release order, and ordinary card notes. The import form can omit Scrum. Seven selected macOS WebKit tests passed on each app. [Change](https://github.com/wekan/welite/commit/0b7773fb8cf2703096f2cf37f5cd137f17228585). [Tests](https://github.com/wekan/weddy/commit/e625480a5504e070a9e5a74583d75e9ea78dc9c3).

- Nullboard exports and imports preserve planned Scrum assignments, release order, and ordinary card notes. The import form can omit Scrum. Six selected macOS WebKit tests passed on each app. [Change](https://github.com/wekan/welite/commit/57479b16f3b259f16c979cd7ffc2c5003fcf8026). [Tests](https://github.com/wekan/weddy/commit/d9e4c247d639423b50415139ed634bae781c8c9d).

- Leo outline exports and imports preserve planned Scrum assignments, release order, and ordinary card notes. The import form can omit Scrum. Seven selected macOS WebKit tests passed on each app. [Change](https://github.com/wekan/welite/commit/e9de6beb240622359db4aab0a91b3f2c1ca0b364). [Tests](https://github.com/wekan/weddy/commit/849ac777063ce0b8a8c9d2698b3f3c2b6a619057).

- OPML exports and imports preserve planned Scrum assignments, release order, and ordinary card notes. The import form can omit Scrum. Six selected macOS WebKit tests passed on each app. [Change](https://github.com/wekan/welite/commit/fd2cd0202f40874873df7a0162e7bdefb64da533). [Tests](https://github.com/wekan/weddy/commit/541f1b9311636503153cdcea5855ea2554cce7ea).

- Org mode exports mark sprint and release assignments so that importing the board restores them in order and preserves ordinary card notes. The import form can omit Scrum. Ten selected macOS WebKit tests passed on each app. [Change](https://github.com/wekan/welite/commit/65fca75f4ef3bb9b33e79bbe8ccdca03211aecc2). [Tests](https://github.com/wekan/weddy/commit/5187ce97ac9f10a502625d306e5b1f99982ebc06).

- Obsidian Kanban exports mark sprint and release assignments so that importing the board restores them in order and preserves ordinary card notes. The import form can omit Scrum. Six selected macOS WebKit tests passed on each app. [Change](https://github.com/wekan/welite/commit/012fd31f21e4f934cfad982b3dc8170274bd14c8). [Tests](https://github.com/wekan/weddy/commit/16010c97ad61e270c3539d4124be3db0007cac58).

- Markdown planning names preserve repeated spaces and replace a CRLF line break with one space. The macOS WebKit round-trip test passed for names with repeated spaces. [Test](https://github.com/wekan/weddy/commit/737faf6c986773f6e73f1da0a16c8a2e020892ae).

- The shared macOS WebKit test passed on both apps for exporting a Markdown board and importing the downloaded file into a fresh board. It verified that ordinary card notes, a shared sprint and the order of multiple release assignments survive the round trip. [Test](https://github.com/wekan/weddy/commit/d0b89006d2a900302028dad219cc56d19c4a06e1).

- The Markdown import form lets users omit Scrum assignments. The shared macOS WebKit tests passed on both apps and verified that deselecting Scrum preserves ordinary notes while omitting sprint and release records. Leaving Scrum selected restores the marked assignments. [Tests](https://github.com/wekan/weddy/commit/db901fbd338dc1554c58e410226ee604629e063e).

- Markdown exports mark sprint and release notes so that Markdown imports can restore planned Scrum assignments while preserving ordinary card notes. Three shared macOS WebKit tests passed on each app for export selection, release order, and import of marked assignments. [Tests](https://github.com/wekan/weddy/commit/19aacd43d16c39108db886f8b07b9e17dfd8da76).

- Markdown exports include release names in card notes in assignment order when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled releases, and sprint placement in the Markdown, Org mode and Obsidian exports. [Tests](https://github.com/wekan/weddy/commit/c5282c05952434ff1d2ce0b49a332e1f63270a6f).

- The shared macOS WebKit tests verified that both the todo.txt form and the importBoard method can omit Scrum records while preserving task titles and due dates. [Tests](https://github.com/wekan/weddy/commit/d051b45d1596584b423d4cc58de380ced8eed7b1).

- The todo.txt import form lets users omit Scrum assignments. The shared macOS WebKit tests passed on both apps and verified that deselecting Scrum preserves the task and due date while omitting sprint and release assignments and their records. [Tests](https://github.com/wekan/weddy/commit/c11b3e20b60d508f7153193350125ab0dd674171).

- The shared macOS WebKit todo.txt test passed on both apps and verified that deselecting Scrum removes sprint and release tokens, and that cancelled releases and releases from other boards are omitted without changing the order of eligible releases. [Test](https://github.com/wekan/weddy/commit/4ce1fb467f1b83d0f82586553acef97040970a4a).

- todo.txt imports and exports preserve multiple release assignments in order using repeated `release:<name>` tokens. The shared macOS WebKit round-trip test passed on both apps and verified that repeated names are deduplicated and the first release remains primary. [Test](https://github.com/wekan/weddy/commit/16f8bbbdeaa9353ed7d29392b21fc06d2957cfdc).

- todo.txt imports and exports preserve the primary release assignment using a `release:<name>` token. The shared macOS WebKit round-trip test passed on both apps and verified that cards share one imported planned release and can retain independent sprint assignments. [Test](https://github.com/wekan/weddy/commit/3e26e9677d5350a5aa941d55d09f15fe9dcdd976).

- todo.txt sprint assignments preserve literal underscores, colons and percent signs. The shared macOS WebKit round-trip test passed on both apps and distinguished sprint names with spaces from names with literal underscores. [Test](https://github.com/wekan/weddy/commit/f68d9ef410a08c93f3a7426151d948a918a91ca6).

- todo.txt imports create planned Scrum sprints from `sprint:<name>` tokens. A shared macOS WebKit test passed on both apps, verifying that open and completed tasks share one sprint, keep their titles and dates, and export the sprint token again. [Test](https://github.com/wekan/weddy/commit/3f028c599835c706130b7e9f242bce0a1bbb0539).

- todo.txt exports include assigned sprint names as `sprint:<name>` tokens when Scrum is selected. Three macOS WebKit tests passed on each app for sprint selection, omission of cancelled and other-board sprints, and existing priority, date and list syntax. [Tests](https://github.com/wekan/weddy/commit/7a0458b1444491019243bb220b74a2c6e417adce).

- Notion CSV exports include assigned sprint names in descriptions when Scrum is selected. Three shared macOS WebKit tests passed on each app for independent field selection, omission of cancelled and other-board sprints, and existing Notion CSV and ZIP imports. [Tests](https://github.com/wekan/weddy/commit/2a56a8aa34165afc4d51c91a21d63cf30db61064).

- Vikunja ZIP exports include assigned sprint names in task descriptions when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and existing custom field export. [Tests](https://github.com/wekan/weddy/commit/2135ace3c27d4a0e3d1b09ea6bf00d24a88ce1ea).

- monday.com, Teamwork, Businessmap, Microsoft Planner and Wrike workbooks include assigned sprint names in description cells when Scrum is selected. Five shared macOS WebKit tests passed on each app for independent field selection and omission of cancelled and other-board sprints. [Tests](https://github.com/wekan/weddy/commit/9af3459063ee880f947463b7e42ae480f9af01dd).

- Tasks.org and Super Productivity exports include assigned sprint names in task notes when Scrum is selected. Four shared macOS WebKit tests passed on each app for independent field selection, omission of cancelled and other-board sprints, and the existing backup workflows. [Tests](https://github.com/wekan/weddy/commit/6d26413b3e47a35409832684eae678a37f3a6e5b).

- Obsidian Kanban exports include assigned sprint names in card notes when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing import and export workflow. [Tests](https://github.com/wekan/weddy/commit/1183703c0cca8ee45ce4e9af3025cb2254105865).

- Microsoft Lists and Azure DevOps CSV exports include assigned sprint names in descriptions when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection and omission of cancelled and other-board sprints. [Tests](https://github.com/wekan/weddy/commit/7654e75e2410f9f0a8cab4ced930ea8a8a7eecd8).

- Redmine CSV exports include assigned sprint names in issue descriptions when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing import and export workflow. [Tests](https://github.com/wekan/weddy/commit/9c127819dbe16a2a5dbc9fd9e852a963e53fe1c3).

- Quire CSV exports include assigned sprint names in task descriptions when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing import and export workflow. [Tests](https://github.com/wekan/weddy/commit/351ec8f2a74c49b87775ded2815c5bafb432220f).

- ClickUp CSV exports include assigned sprint names in Task Content when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing import and export workflow. [Tests](https://github.com/wekan/weddy/commit/24291a0fee3886bda2a1be84fd20ff2db7fd0e3b).

- Focalboard exports include assigned sprint names in card text blocks when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing import and export workflow. [Tests](https://github.com/wekan/weddy/commit/5441858cc866777630d18095c4c6296852fef1a5).

- Org mode exports include assigned sprint names in card notes when Scrum is selected. Three shared macOS WebKit tests passed on each app for independent field selection, omission of cancelled and other-board sprints, and existing planning and custom field behavior. [Tests](https://github.com/wekan/weddy/commit/80b7b5a0276eca4d6c43478e1e22fece99c2589d).

- Taskwarrior JSON exports include assigned sprint names in the WeKan description field when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing Taskwarrior import workflow. [Tests](https://github.com/wekan/weddy/commit/88e4c877d801627ddda9b6cb37788ee4145bc754).

- TickTick CSV exports include assigned sprint names in task content when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and the existing TickTick backup workflow. [Tests](https://github.com/wekan/weddy/commit/2db2407f85cebac5c5c0e3c4e4ed826fa9845a2b).

- MBOX and ENEX exports include assigned sprint names in message and note bodies when Scrum is selected. Shared macOS WebKit tests passed on both apps, verifying independent field selection and excluding cancelled and other-board sprints. [Tests](https://github.com/wekan/weddy/commit/af043bacf172743c22139cabcf76b712fe295081).

- Kanri and Nullboard exports include assigned sprint names in card descriptions or notes when Scrum is selected. Four shared macOS WebKit cases passed on each app, covering independent field selection, omission of cancelled and other-board sprints, and existing card and list data. [Tests](https://github.com/wekan/weddy/commit/3992abd7b939bded8ea91abada7cc1435df05989).

- Todoist and MeisterTask CSV exports include assigned sprint names in task descriptions or notes when Scrum is selected. Four shared macOS WebKit cases passed on each app, covering independent field selection, omission of cancelled and other-board sprints, and existing CSV round trips. [Tests](https://github.com/wekan/weddy/commit/df5f8fc93445eb0e8a8f15bddab38564889a880e).

- OPML and Leo exports include assigned sprint names in card notes when Scrum is selected. Four shared macOS WebKit cases passed on each app, covering independent field selection, omission of cancelled and other-board sprints, and existing outline metadata. [Tests](https://github.com/wekan/weddy/commit/7580759bd64cdb4273de841764ce9f81704035b6).

- Markdown exports include the assigned sprint name in card notes when Scrum is selected. Shared macOS WebKit tests passed on both apps for independent field selection, omission of cancelled and other-board sprints, and existing Markdown task details. [Tests](https://github.com/wekan/weddy/commit/3a8fbe5cb6d91cf722a3c2f11a98d856a214a022).

- GitHub, Gitea and Forgejo issue exports preserve the assigned sprint name in the issue body when Scrum is selected. Shared macOS WebKit tests passed on both apps for these formats and GitLab's native iteration and milestone export. [Tests](https://github.com/wekan/weddy/commit/41527fd5ebe66c7a536649d03c3fec0df9789efc).

- Trello ZIP exports preserve the assigned sprint name in card descriptions inside `board.json` when Scrum is selected. Shared macOS WebKit tests passed for Trello JSON and ZIP on both apps, verifying independent field selection and excluding cancelled sprints and sprints from other boards. [Tests](https://github.com/wekan/weddy/commit/ac99c3b50992ed7c1c6a4c1a7733077e8f901c2d).

- Trello JSON preserves the assigned sprint name in card descriptions when Scrum is selected. Shared macOS WebKit tests passed for Trello, Zenkit, Kanboard and Deck on both apps, verifying independent field selection and excluding cancelled sprints and sprints from other boards. [Tests](https://github.com/wekan/weddy/commit/687ce2881d2b1fa78dd6fc3f7dacdc21766d5797).

- Zenkit JSON preserves the assigned sprint name when Scrum is selected. Shared macOS WebKit tests passed for Zenkit, Kanboard and Deck on both apps, verifying independent field selection and excluding cancelled sprints and sprints from other boards. [Tests](https://github.com/wekan/weddy/commit/5f43148318b880fe2b69a879b0bf669be0dbc217).

- Kanboard JSON preserves the assigned sprint name in task descriptions when Scrum is selected. Shared macOS WebKit tests passed for Kanboard and Deck on both apps, verifying independent field selection and excluding cancelled sprints and sprints from other boards. [Tests](https://github.com/wekan/weddy/commit/8df2b274e83d01f042d488d275b7fea2c7d07882).

- Nextcloud Deck JSON preserves the assigned sprint name in card descriptions when Scrum is selected. The shared macOS WebKit test passed on Weddy and WeLite. It verified that the description and sprint can be selected independently and that cancelled sprints are omitted. The shared test also verified that cards referring to another board’s sprint omit that sprint name. [Scope test](https://github.com/wekan/weddy/commit/ff5ef3f5cd7cad9e92f57f2b23abdbccb81d9b84). [Test](https://github.com/wekan/weddy/commit/abadc2402ad7466dfd75ba986c1d800a1ad79b89).

- Three macOS WebKit Activity Recovery cases verified comment scope for removed cards. A matching mention reaches the saved card member, while comments on a different card or board leave ordinary watcher delivery intact. [Tests](https://github.com/wekan/weddy/commit/aa26698519d35dacb6399626713c0771a4705ab3).

- Activity Recovery recognizes quoted and adjacent mentions when rebuilding a notification plan. macOS WebKit verified delivery for valid quoted and adjacent board mentions and ordinary handling for malformed quotes. [Test](https://github.com/wekan/weddy/commit/2ef0b8505df08abce63074ee843e5dfaa50457bf).

- Activity Recovery retains the author when rebuilding a plan for a board mention that selects them. macOS WebKit verified that an ordinary comment is suppressed for its author and a comment mentioning the board members reaches the eligible author. [Test](https://github.com/wekan/weddy/commit/08d4165f6cd7fe26c15322f06c56d5be69231bda).

- Activity Recovery includes previous swimlane watchers when rebuilding a missing notification plan. macOS WebKit verified that a tracking member receives the notification and a muted member does not. [Test](https://github.com/wekan/weddy/commit/4e860a03d60d88bf970d3092f567989cb7b4cf29).

- Activity Recovery honors `BIGEVENTS_PATTERN` when rebuilding missing plans. macOS WebKit verified that a matching event reaches a tracking member, a nonmatching event leaves ordinary delivery in place, and the muted member stays excluded. [Test](https://github.com/wekan/weddy/commit/0b1cf63b29204d320081b8024cd25da9bda5a637).

- Activity Recovery uses the assignee for direct assignment delivery and falls back to the member ID when the assignee field is empty. Three macOS WebKit cases verified ordinary tracking, direct delivery when a mention suppresses ordinary tracking, and the exact assignment opt-out. [Tests](https://github.com/wekan/weddy/commit/6b094faa5281f50cd7c028a258569f0c80288145).

- The macOS Free Pascal timezone suite verified Activity Recovery interval delivery during Lord Howe’s repeated half-hour and quiet hours ending in its skipped or repeated half-hour. Daily, interval, and quiet-hours scheduling now have direct coverage for both hour and half-hour transitions.

- Two macOS WebKit tests verified that rebuilding a missing Activity Recovery plan respects a muted board for direct assignments and still delivers to the assignee when they explicitly watch the card. [Tests](https://github.com/wekan/weddy/commit/dd8c354a0a5cffb8353be39c05d57a7d5a762bc6).

- Activity Recovery reads comment mentions only from the activity’s board and card when rebuilding a plan. Three macOS WebKit cases passed, including a matching mention and a different-card comment that leaves ordinary watcher delivery intact. [Test](https://github.com/wekan/weddy/commit/17acd7340f311a4e7061483af2d57dcf4fd3872f).

- Activity Recovery honors the exact assignment notification opt-out used by WeKan and Weddy. The macOS WebKit test verified that lowercase `false` suppresses the direct notification and uppercase `FALSE` preserves it when rebuilding a missing plan. [Test](https://github.com/wekan/weddy/commit/17238e5b76d312ec37d5f30da0abe52c1766e164).

- Activity Recovery scopes live-card watcher and mention lookups to the activity board. macOS WebKit verified that rebuilding a missing plan ignores card and previous-list watchers on other boards and retains valid tracking recipients. [Card watcher test](https://github.com/wekan/weddy/commit/0ef95a17e468fe0fdb6c49ab4c089650cbbfd572).

- All seven Activity Recovery email scheduling browser cases passed together in macOS WebKit after the timezone scheduler changes. They verify rebuilding a missing plan and queuing email for interval and daily schedules, same-day and overnight quiet hours, member timezones, and board timezone fallback.

- The macOS Free Pascal timezone suite verified Activity Recovery quiet hours that end during New York’s spring gap or repeated autumn hour, including delivery at the exact end of quiet hours.

- The macOS Free Pascal timezone suite verified Activity Recovery interval deadlines across New York’s spring gap and within both occurrences of the autumn repeated hour.

- The macOS Free Pascal timezone suite verified Activity Recovery’s daily deadlines during and after Lord Howe’s half-hour spring gap and autumn overlap.

- The timezone suite now exercises the daily scheduler used by Activity Recovery at the New York spring gap and autumn overlap. It verifies the next deadline before and after each transition. The macOS Free Pascal suite passed.

- All five shared Activity Recovery cases passed together in macOS WebKit without retries, with Weddy’s shared worker. They cover localized reports, pagination, aggregate export, administrator access, recipient denial, pause and retry, and confirmed cancellation.

- WeLite now includes the full shared Activity Recovery spec. The manual retry case passed in macOS WebKit with the shared worker. The report shows when delivery is paused, identifies rejected recipients, and verifies that a stored plan queues mail once after recipient access is restored.

- The shared Activity Recovery cancellation test passed in macOS WebKit with Weddy’s shared worker. Dismissing confirmation leaves the intent unchanged. Confirming cancellation stops delivery, prevents resume and retry, and safely removes retained activity and plan payloads, including for a missing activity.

- The shared Activity Recovery report tests passed in macOS WebKit in English, Southern Sotho, and Hawaiian. They verified literal search, pagination, disabled retries for missing activities, aggregate CSV export, and admin-only access. The localized report strings come from the WeKan catalogs.

- WeLite now includes the full shared Email Recovery controls spec. The compacted cancellation case passed in macOS WebKit with the shared worker and receipt sweeper enabled. Replaying a compacted cancellation preserves jobs queued later, does not increase the cancellation count, and is denied to ordinary users.

- Five shared Email Recovery cases passed in macOS WebKit with Weddy processing the shared queue. They verified that a slow recipient does not block another recipient, a full SMTP worker pool does not consume retry attempts, and greeting, idle, and total timeouts close their sockets and retain mail for retry. The timeout cases use the worker settings specified by the shared tests.

- The shared macOS WebKit SMTP test passed on both apps. It verified that pause holds new mail, resume delivers it, repeated cancellation preserves later jobs, and a busy control can be retried after the delivery lease clears. [Shared test](https://github.com/wekan/weddy/commit/d6db0dc85972da4b6aa15955343d08629fc3bb6b).

- The shared macOS WebKit test passed on both apps. It verified that Email Recovery groups and paginates recipient jobs, includes paused recipients with empty queues, exports aggregate counts, and denies access to non-admins. [Shared test](https://github.com/wekan/weddy/commit/0c729939873f1023826a993aef0cf2e286bdc190).

- Two shared board-loading tests passed on Weddy and WeLite in macOS WebKit without retries. They verify that the board loads within ten seconds and renders all three seeded lists.

- Board Table respects the board’s card dragging setting. The shared macOS WebKit test passed on both apps and verified that turning off dragging leaves the Move form available. [Shared test](https://github.com/wekan/weddy/commit/5b8d204d242917c4656d869e59fec6b53d82115d).

- All eight shared Board Table cases passed together in macOS WebKit on Weddy and WeLite without retries. The suite covers filtering, responsive columns, sorting, search and pagination, card creation and moves, date settings, swimlane grouping, and History undo and redo for date edits and moves.

- Board Table hides date columns disabled in both card and minicard settings and displays minicard-only dates without an editor. Verified in macOS WebKit. [Shared test](https://github.com/wekan/weddy/commit/ab698cf91e33378231b0f60d54b0ac6faaa00dc1).

- The shared macOS WebKit test verified that Board Table creates exactly one card-creation activity with the correct author, list, and swimlane. [Shared test](https://github.com/wekan/weddy/commit/ed24ac2ace4695efd4953f6d3c2979c55087e2e5).

- The shared macOS WebKit test verified that Board Table move forms record one History row per successful move. Undo and redo of a cross-swimlane move restore the exact list, swimlane, and sort position. [Shared test](https://github.com/wekan/weddy/commit/d8b63c3de49821f6504f6fafb473c0025d6fa4e1).

- Board Table drag-and-drop records the card position before and after the move in one History entry. The shared macOS WebKit test passed on both apps and verified that undo and redo restore the exact list and saved order. [Shared test](https://github.com/wekan/weddy/commit/4353825cac74b7592c21edf800b1ccb6f26fc70b).

- The shared macOS WebKit test verified that setting and clearing Received, Start, Due, and End dates from Board Table records the exact timestamps in History. Undo restores the original timestamp after clearing it, and redo clears it again. [Shared test](https://github.com/wekan/weddy/commit/6e2f38356d5e4eb10b8881431fdbb4fe8800cd01).

- Dragging a Board Table row onto another card moves it immediately before the target in its list and swimlane. The shared macOS WebKit test passed on both apps, verifying destination, card order, and search retention. [Shared test](https://github.com/wekan/weddy/commit/70f7f8624a99c4492df2dd27671534e36ba3edce).

- Board Table has sortable Received and End columns with inline date pickers. Two shared macOS WebKit tests passed on both apps, verifying that all four date fields can be set and cleared without losing the search and that narrow screens hide the date columns. [Shared test](https://github.com/wekan/weddy/commit/0456ce29770169991016c7ec17943c7e6bde519a).

- Board Table can set and clear Start and Due dates using the card date picker. The shared macOS WebKit test passed on both apps and verified that changes persist and the active search survives. [Shared test](https://github.com/wekan/weddy/commit/6cec7c2c4ef0984cd37c36aa10decd1dfc8ec7fe).

- Board Table hides date, member, assignee, and label columns at widths up to 800 pixels. The shared macOS WebKit test passed on both apps and verified that title, list, swimlane, and move controls stay visible and that widening the viewport restores the columns without clearing title wrapping. [Shared test](https://github.com/wekan/weddy/commit/effddd814263406a99e8082ed873cbeff7844c06).

- All six shared Board Table cases passed together in macOS WebKit on Weddy and WeLite without retries. They cover label filtering, title wrapping, sorting, search and pagination, card navigation, creation and moves, invalid destinations, and swimlane grouping.

- Board Table validates active lists and swimlanes for both card creation and moves. The shared macOS WebKit test verified that a mismatched destination creates no card and a valid destination succeeds. [Shared test](https://github.com/wekan/weddy/commit/bbc1875f474d6ca2343d2dda4764a310996904b0).

- Board Table rejects moves to a list belonging to another swimlane. Shared list headers keep lists selectable across swimlanes. The shared macOS WebKit test verified a valid cross-swimlane move and rejection of a mismatched destination without moving the card. [Shared test](https://github.com/wekan/weddy/commit/de1ab1b9871b3bfb04439088790b06526efff5c9).

- The shared macOS WebKit test verified that moving a card to another list from Board Table updates its saved destination and preserves the current search. [Shared test](https://github.com/wekan/weddy/commit/5be32acf04e944c9884bd05015f6ff15676f97c5).

- The shared macOS WebKit test verified that Board Table creates a card in the selected list and swimlane and preserves the current table search. [Shared test](https://github.com/wekan/weddy/commit/f422baa7d762928309e1b894463447514ce07f85).

- The shared macOS WebKit test verified that Board Table preserves the selected label filter and title sort while opening and closing a card, and restores hidden rows when the filter is cleared. [Shared test](https://github.com/wekan/weddy/commit/0358bbeef2a463a4cf7f4b691b30dead5d19cf86).

- Board Table search matches the displayed color of unnamed labels. The shared macOS WebKit test verified case-insensitive color matching and excluded cards without the label. [Shared test](https://github.com/wekan/weddy/commit/823b472aadc444a043e167364939acfdf35400a1).

- The shared macOS WebKit test verified that opening and closing a card on the second page of Board Table search results preserves the query and page. [Shared test](https://github.com/wekan/weddy/commit/192e10d1c0b3284a7fe333a3f878166990eb0285).

- The shared WebKit test verified Board Table search and pagination, including case-insensitive title matching, query retention and the empty result. [Shared test](https://github.com/wekan/weddy/commit/13f45236915543867fc55c0840e681c320f31e37).

- The shared macOS WebKit test verified the Members, Assignees and Labels columns in WeLite Board Table, including username and label-color display and sorting in both directions. [Shared test](https://github.com/wekan/weddy/commit/3280134950b49ec55051b74f796a61702db4c335).

- The shared macOS WebKit test verified WeLite's Board Table Start and Due columns alongside Weddy. It covered same-day times, undated cards, and both sort directions. [Shared test](https://github.com/wekan/weddy/commit/db7186f9c1acd8bc5fcbced4148b8984fe664995).

- The shared macOS WebKit regression verified that reloading Board Table preserves descending title order and its sort indicator on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/ea4607b5639f4f16d4cdd6b149113351b8e7d344).

- Table view restores the saved swimlane grouping when reopened from a plain board URL. The macOS WebKit test verified reopening after enabling and disabling grouping.

- All four shared Board Table regressions passed together in macOS WebKit on Weddy and WeLite without retries. They cover label filtering, saved view selection, full-width title wrapping, sorting, and swimlane grouping.

- Board Table fills the available width and lets users wrap long card titles. The shared macOS WebKit test passed on Weddy and WeLite, verifying ellipses before toggling and wrapping after reload. [Shared test](https://github.com/wekan/weddy/commit/1849322b141ae00a39750104cc746ddcda986427).

- Board Table can group cards by swimlane. The shared macOS WebKit test passed on Weddy and WeLite, verifying group headings, card rows, and persistence on reload. [Shared test](https://github.com/wekan/weddy/commit/176a479399727a573a534d1a0e429ed57c26ffb3).

- Board Table headings support ascending and descending sorting. The shared macOS WebKit test passed on Weddy and WeLite, verifying title order in both directions and the ascending indicator when switching to List. [Shared test](https://github.com/wekan/weddy/commit/9b9052ca5480021b7290a12a3da0468aca488884).

- Choosing Table view saves it as the personal view for that board. The shared macOS WebKit test passed on Weddy and WeLite and verified that Table view stays visible after reopening the board and while opening and closing a card. [Shared test](https://github.com/wekan/weddy/commit/749472e508e40618c20e989495ec7f8966d201ff).

- The macOS WebKit regression verified that the Board Table view shows only cards matching the selected label and restores hidden rows when the filter is cleared.

- The shared macOS WebKit test verified that board label filtering keeps the selected label checked and shows only matching cards on Weddy and WeLite. Clearing the filter restores the hidden cards. [Shared test](https://github.com/wekan/weddy/commit/1a8d86b6c318d83b8afd039f28691008bcbb8152).

- The shared macOS WebKit test verified that selecting a member in the board filter sidebar keeps matching cards visible, hides other cards, and restores them on reset in Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/9908a0ce6a9b73a04f4c3674f76d1d2f245f0a38).

- The shared macOS WebKit test verified that board title filtering keeps the matching card visible and that clearing the filter from the sidebar brings other cards back on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/06daba20b00c2ea324246542ea38e905b6f4ece1).

- The shared macOS WebKit test verified that moving a card from the second page of global search preserves both the query and page number on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/364e59ff39e9aec118bce6344c1b3b1ed624a9bf).

- The shared macOS WebKit test verified that moving a card from global search saves the new list and keeps the card visible under the same query on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/134a4b6e598e43a0e543bece3866759bf4c7c3a4).

- The shared macOS WebKit test verified that opening the second page of global search directly preserves the query and results on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/dbeee929707ec6131a67002012b724a0a3a9e648).

- The shared macOS WebKit regression verified stable global search pagination on Weddy and WeLite when all results have the same due date. Cards keep their ID order across page changes. [Shared test](https://github.com/wekan/weddy/commit/d9d8c7cf99d1dd27a5f48bc09a4900b79ec17fc1).

- Global search exposes the shared Next and Previous controls. The macOS WebKit test verified paging forward and back for both a title predicate and a text query with explicit due-date sorting.

- The shared Haitian Creole attachment search test passed in macOS WebKit on Weddy and WeLite. It verified the translated help, attachment predicate, and negation.

- Activity Recovery’s Retry all action shows localized completed and pending totals. The macOS WebKit test verified the displayed counts after retrying a queue with invalid and paused intents.

- All 23 Activity Recovery browser tests passed in one macOS WebKit run without retries, including shared SMTP delivery, bulk retry, rebuilding missing plans, timezone scheduling, and assigned-only delivery.

- Activity Recovery requires a live assigned card when delivering to an assigned-only recipient. The macOS WebKit test verified that a saved plan remains pending after card deletion and sends no notification.

- A macOS WebKit test verified that an assigned-only watcher receives a rebuilt notification for their assigned card while a board-wide activity stays outside their notification scope.

- Rebuilt activity notification plans omit assigned-only watchers when the activity is outside their assigned cards. The macOS WebKit test verified that another eligible watcher still receives the board notification.

- WeLite preserves both the member and the assignee when rebuilding an assignment notification plan. The macOS WebKit test verified that both tracking board members receive a tray notification.

- Activity Recovery scans bulk retries in batches of 100 intents. The macOS WebKit test verified that it continues past a full batch of invalid intents, completes an eligible plan, and leaves a paused plan pending.

- A macOS WebKit test verified that a rebuilt daily activity email uses the board’s Asia/Kolkata timezone when the recipient’s saved timezone is invalid.

- The macOS timezone regression verifies that a local delivery time on Apia’s skipped date moves forward by 24 hours while preserving the local time of day.

- Recovery email scheduling can choose the second occurrence of a repeated local time when the first has already passed. The macOS timezone regression verified a delivery scheduled during the repeated New York hour.

- A macOS WebKit test verified that a rebuilt activity email due at 13:37 in Asia/Kolkata is queued for 14:00 local time when quiet hours end, with 08:30 UTC stored in the shared outbox.

- Recovery schedules support both Julian-day formats in recurring timezone rules. The macOS test verified that one-based Julian day 60 skips February 29 and zero-based day 59 includes it.

- Recovery schedules honor recurring month-and-week daylight-saving rules after the final explicit timezone transition. The macOS test covered skipped and repeated local times and future offsets in both hemispheres.

- Recovery schedules honor timezone files that specify a permanent offset after the last explicit transition. The macOS test verified both conversion directions for Asia/Kolkata in 2100.

- The macOS zoneinfo test also verified the skipped and repeated local times during Lord Howe’s half-hour daylight-saving transitions.

- Rebuilt activity schedules shift skipped local times forward by the daylight-saving gap and use the first occurrence of a repeated local time. The macOS zoneinfo test verified both transitions in America/New_York.

- WeLite uses the configured timezone from host zoneinfo for rebuilt activity email schedules, with UTC as the fallback. Five macOS WebKit tests passed, including daily delivery in Asia/Kolkata and overnight quiet hours in UTC.

- A macOS WebKit test verified that a rebuilt email due at 23:30 UTC is queued for 06:00 UTC the following day when quiet hours run from 22:00 to 06:00.

- WeLite scopes list watchers to the activity board when rebuilding notification plans. Two macOS WebKit tests verified that retry completes when the previous list belongs to another board and still reaches previous-list watchers on the activity board.

- Rebuilt activity emails defer delivery until the end of a configured UTC quiet window. Three macOS WebKit scheduling tests passed, including a daily email moved from 13:37 to 14:00 UTC.

- Rebuilt activity emails support a daily UTC delivery time. Both macOS WebKit scheduling tests passed and verified outbox timestamps for daily and interval delivery.

- Rebuilt activity emails use configured interval scheduling in UTC. The macOS WebKit test verified that a 60-minute interval queues the email at the next UTC hour.

- Rebuilt activity emails use recipient, board, and site grouping settings in that order. The macOS WebKit test verified the shared outbox key for card grouping.

- Rebuilt activity emails use the localized activity sentence for the exact recovered event. The macOS WebKit test verified that a card title is literal in plain text and escaped in HTML.

- Activity Recovery can queue email when rebuilding a missing plan for a board activity. The macOS WebKit test verified that a watcher who enables email and disables tray notifications receives a queued email job.

- Activity Recovery resolves card-member and card-assignee mentions using the saved snapshot of a removed card. A macOS WebKit test verified delivery to a tracking board member named by a card-member mention.

- Activity Recovery uses the saved card snapshot to find participants and watchers when rebuilding a tray plan for a removed card. Three macOS WebKit tests passed, including delivery to a watcher from the snapshot after card removal.

- Activity Recovery includes watchers of the previous list when rebuilding a missing plan for a list move. The macOS WebKit test verified tray delivery to a previous-list watcher and completion of the intent.

- When Activity Recovery builds a missing plan, it resolves each watcher’s tray preference before retrying. Two macOS WebKit tests passed, including delivery to an opted-in watcher alongside an opted-out watcher and rollback when a saved plan’s recipient later opts out.

- Activity Recovery uses WeLite’s board tray recipient selection when an activity has no saved plan. A macOS WebKit test verified delivery to a board watcher and completion of the intent.

- Activity Recovery retries an activity without a board when it has no saved plan. The macOS WebKit test verified that it completes the intent and writes a compact receipt with the same checksum as the shared planner’s empty plan.

- A macOS WebKit test verified that retrying activity email from WeLite queues a job that the shared Weddy worker sends once to a local SMTP sink. The worker retains a sent receipt and clears the message body. [Browser test](https://github.com/wekan/weddy/commit/646a62e36ea2a9d4ab3b7465b41c4b7efa549623).

- Activity Recovery retries saved email plans by adding deduplicated jobs to the shared outbox in the same transaction as the completion receipts. Five macOS WebKit retry cases passed, including a check for the shared job ID and delivery timestamps.

- A macOS WebKit regression verified that Activity Recovery keeps a tray plan pending and rolls back all deliveries when a recipient opts out. Retrying after the recipient opts back in delivers one notification to each recipient. [Browser test](https://github.com/wekan/weddy/commit/fb4621c0ffd615b705e45cf79fc52903c72bf49e).

- Activity Recovery retries saved tray-only plans in the same SQLite transaction as the completion receipts. The macOS WebKit test verified delivery to a new recipient and preservation of one existing notification.

- Activity Recovery checks administrator access before scanning for bulk retry, including when the queue is empty, and rechecks access if a single retry transaction fails. The SQLite regression and both macOS WebKit retry cases passed.

- Activity Recovery offers Retry all for eligible saved plans with zero recipients. The macOS WebKit test verified that it completes an eligible plan outside the report search and leaves a paused plan pending.

- Activity Recovery offers Retry on eligible saved plans with zero recipients. The macOS WebKit test verified that clicking it completes the intent, compacts the saved plan and removes the row.

- The Activity Recovery retry method can complete a saved plan with zero recipients and compact both records atomically. The FerretDB-format SQLite test verified administrator access, paused and busy handling, and an idempotent repeat. [Implementation and test](https://github.com/wekan/welite/commit/ecf812a1493d53bf77356a1a4176cc936e3dcbf3).

- Activity Recovery marks saved plans with an incorrectly typed version or dispatcher as inconsistent. The FerretDB-format SQLite test verified that a matching checksum does not make either plan valid. [Fix and regression](https://github.com/wekan/welite/commit/a2e8e07d8d9f3f9aff9890a82ebdd7f5188e303f).

- Activity Recovery counts each intent once when saved delivery reservations overlap. The FerretDB-format SQLite test verified that an active reservation blocks row controls and that an expired reservation alone leaves them available. [Fix and regression](https://github.com/wekan/welite/commit/5218fed3b4e528ebfa192efdb101939918406106).

- Activity Recovery reports one invalid row when an intent has duplicate delivery controls. The FerretDB-format SQLite regression verified that the report exposes no controls and counts the intent only once. [Fix and regression](https://github.com/wekan/welite/commit/8d089289e216da6910d1dac8c6fa6a1f99337a51).

- Activity Recovery refreshes the report while a delivery reservation is active and restores row controls when it clears. Shared macOS WebKit tests passed on both apps and confirmed that idle reports make no repeat requests. [Shared tests](https://github.com/wekan/weddy/commit/e85dec35e48fda746454ae435032aef1bbc3a53a).

- Card History search finds the previous comment text despite different casing and surrounding spaces. The shared macOS WebKit tests applied the Comments filter, verified that only the matching row remained, and restored the earlier text after edits from both the card and REST. Both cases passed on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/885ea802f35d4f8b343808e603e636d91d98bcfd).

- Shared search help tests passed in macOS WebKit on Weddy and WeLite. They verified that Corsican help explains missing due dates, descending sort and case-insensitive text, and that Southern Sotho help explains positive and negative integer values. [Shared test selection](https://github.com/wekan/welite/commit/f2113107396ec95ea13d4c9012f6606bfbeb6bbb).

- The HTML5 card menu accepts custom hex colors. The macOS WebKit regression verified saving a custom color, rendering it on the opened card, reopening the picker with the saved value, and removing it.

- The card color picker shows a translated Unset option for uncolored cards. The shared Tamazight macOS WebKit test verified the initial selection, the separate Remove action, and the Indigo workflow in both apps.

- The card color picker opens with the saved named color selected. The shared Tamazight macOS WebKit test verified selecting Indigo, reopening the picker, and removing the color in both apps.

- The card color picker offers the full named palette with translated color names. The Tamazight macOS WebKit test verified selecting and removing Indigo.

- The HTML5 card menu can set or remove a card color. The Tamazight macOS WebKit test verified the translated removal label, saved color and updated card header.

- HTML5 list menus open a translated archive confirmation and submit through the existing list archive operation. The Tamazight macOS WebKit regression verified both cancelling and archiving a list. The REST route retains its original scope checks, and the shared REST archive, restore and access-denial test passed.

- The Tamazight browser regression verifies that numeric totals exclude fields hidden from totals and that the total tooltip uses the translation. It passed in macOS WebKit and is enabled in the HTML5 manifest.

- HTML5 board tooltips use the translated sidebar toggle and swimlane actions labels. The Tamazight WebKit assertions passed for both tooltips.

- HTML5 board headers translate the default swimlane title while preserving its stored name in the rename form. The focused Tamazight browser regression passed in macOS WebKit and is enabled in the HTML5 test manifest.

- The shared macOS WebKit regression verified that a linked-card rename returns HTTP 403 when the source board is read-only for the editor. Both stored titles were preserved in both apps.

- Editing a linked card title updates both the link and its source when the user can edit both boards. The complete linked-card reload and title-edit regression passed in macOS WebKit. The regression is enabled in the HTML5 test manifest. A rename rolls back if the link changes target or either card is archived before the write.

- Opened linked cards show read-only custom fields from readable source cards. The macOS WebKit reload runs verified a source text field in both apps.

- Opened linked cards show locations from readable source cards when the board allows locations. The macOS WebKit reload runs verified the source location and sticker in both apps.

- Opened linked cards render stickers from the readable source card when the board allows stickers. The macOS WebKit reload case found the source sticker on the opened card.

- Opened linked cards show member avatars from the source card when the viewer can read it. Both apps passed the shared macOS WebKit regression.

- Opened cards show stored member avatars alongside usernames in the HTML5 view. The macOS WebKit regression verified the rendered avatar URL. [Shared test](https://github.com/wekan/weddy/commit/2e093edf6c8185525df49d4dd2867aee4d6ab1d8).

- The shared macOS WebKit regression for cross-board card moves is enabled in the test manifest. Both apps verified that moved cards receive a unique finite position and stay visible.

- The 18 card operations cases selected in the local test runs passed in macOS WebKit on both apps, including checkbox toggling and editing, card movement and archiving, and multi-selection updates. [Checkbox test timing fix](https://github.com/wekan/weddy/commit/f0f1a21).

- The test manifest now runs the full card opening and view-mode suite. All 10 cases passed in macOS WebKit on both apps, including mobile Search navigation, full-screen card links and Markdown links in minicard titles.

- PDF attachment indexing tries the next extractor when command-line output contains only Unicode whitespace. The extractor harness verified fallback from Poppler to MuPDF for nonbreaking and ideographic spaces. The linked SQLite HTTP test also verified attachment search and deletion using simulated output from both tools.

- Native macOS PDF attachment indexing skips whitespace-only pages, including pages containing only nonbreaking spaces, so they do not consume the text budget. The PDF extractor harness passed, including UTF-8 page order and the exact byte limit. The PDFKit-only HTTP tests passed with linked and CLI SQLite, covering search across a whitespace-only PDF page, download of the original bytes and search cleanup after deletion.

- All 10 shared Recovery summary and export browser tests passed in macOS WebKit on both apps, including report navigation, cancellation receipts and email queue controls. [Shared suite](https://github.com/wekan/weddy/blob/2a475c0/tests/wekan/tests/playwright/specs/recovery-summary-export.e2e.js).

- Activity Recovery displays IDs and creation time from the cancellation receipt when a cancelled intent still contains an older activity payload. [Shared test](https://github.com/wekan/weddy/commit/2a475c038840d9e900f2b95cad2a5d8d8db9915d).

- Activity Recovery searches include top-level activity, board and card IDs even when the intent also has nested IDs. The shared macOS WebKit test verified a search by a legacy board ID in both apps. [Shared test](https://github.com/wekan/weddy/commit/7fd7153164b7739d360c0f198be6cf9bdf365419).

- Email and activity Recovery reports ignore surrounding spaces in searches. Both shared macOS WebKit tests passed. [Shared test](https://github.com/wekan/weddy/commit/d06f3a8dc9016ead1546ec8b2935646fe55f7b0c).

- Searching or paging through the email or activity Recovery report preserves the other report’s filters and page. Both report navigation regressions passed in macOS WebKit. [Shared test](https://github.com/wekan/weddy/commit/6d5a09b44e556ebe9a22e55f81bce038340a9643).

- Global String Template alternatives can match input containing every control character from 1 through 31 by using an unused ASCII letter as the internal match marker. Both Pascal harness modes verified that the input prefix and a literal trailing dollar are preserved.

- Global String Template alternatives preserve support for long replacement templates when the internal match markers would exceed the template length limit. Both Pascal harness modes verified an replacement at the full 8,192-byte limit.

- The portable String Template matcher now collects the match and its replacement in one search for each global alternative match. Both Pascal harness modes and the shared macOS WebKit regression verified 1,400 multiline replacements. [Shared test](https://github.com/wekan/weddy/commit/417e58f7e74e3e41e8b874a2bb651c4ecf42f902).

- The portable String Template matcher gives global alternatives a separate search budget from the output limit. Both Pascal harness modes verified 500 replacements with named captures across CRLF delimiters. The shared macOS WebKit test verified all 500 replacements across alternating branches on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/51eab4938f2a3efeb6e2b593944e74820434daaf).

- The portable String Template matcher handles lazy ranges whose required count exceeds the expansion budget for optional fixed-width captures. It bounds expansion by the subject length and preserves the empty capture from the final required iteration. Both Pascal harness modes passed. The shared macOS WebKit regression passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/4c74333e5278b3f00aadf3e010b6a9cb72647969).

- The shared macOS WebKit test verified that deeper String Template alternatives clear inactive named captures between global matches across mixed LF and CRLF, on minicards and opened cards in both apps. Both Pascal harness modes passed. [Shared test](https://github.com/wekan/weddy/commit/0001c1fdef3a003c490288695a138c425c273c3a).

- The portable String Template matcher now preserves enclosing and branch-specific captures across nested alternatives with their own variable-width newline delimiters. Both Pascal harness modes and all 30 shared macOS WebKit cases passed. [Shared test](https://github.com/wekan/weddy/commit/17276d8e5d9722e3915a78bd94ee9a616c6a7333).

- The shared macOS WebKit test verified that named captures retain their values when alternatives use different bounded repeats followed by a variable newline or a literal LF, on minicards and opened cards in both apps. Both Pascal harness modes also passed. [Shared test](https://github.com/wekan/weddy/commit/d8db8f28ab4cc26ad46b7dcf3c998ae1773c2f40).

- The shared macOS WebKit test verified branch-local captures across a variable newline in one String Template alternative and a literal LF in another, on minicards and opened cards. Both Pascal harness modes also passed. [Shared test](https://github.com/wekan/weddy/commit/454bc333b94c1bf69dd9103705ad69c145ab7c59).

- The shared macOS WebKit test verified explicit String Template LF mode combined with UTF mode on minicards and opened cards. [Shared test](https://github.com/wekan/weddy/commit/0d0ce3916ea90755fa34c9f5c0d1b55f8df0d052).

- The shared macOS WebKit test verified explicit String Template UTF mode with named Unicode captures across a CRLF delimiter on minicards and opened cards. [Shared test](https://github.com/wekan/weddy/commit/267c8b6a6c7f0f346c06a8e1d7f920dc458f6d04).

- Shared macOS WebKit tests verified that String Template newline directives limit matches to CR and LF and allow a later Unicode override on minicards and opened cards. [Shared test](https://github.com/wekan/weddy/commit/0ea60eecee205d9f1d4b6077fcda596cc1488275).

- String Template regressions verify that `\R` matches after POSIX character classes and classes beginning with a literal closing bracket, and is rejected inside those classes. Both Pascal harness modes passed. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/6e0021a4f353b66a7c04f886f194797f50761e0e).

- The shared macOS WebKit test verified a 1,200-character String Template capture between mixed CRLF and LF delimiters on minicards and opened cards. [Shared test](https://github.com/wekan/weddy/commit/931eaaebb8cd98494b52312b151a7107a19cf8ec).

- The portable String Template matcher preserves enclosing and branch-specific named captures when nested alternatives share variable-width newline delimiters (`\R`). Both Pascal harness modes verified mixed LF and CRLF input and preservation of unmatched input. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/67c0de07d6f31fa784f1a8c692b0264f1f0de817). This completes the shared-delimiter case, alongside the verified literal LF and CRLF prefixes and suffixes.

- Global multiline String Template replacements preserve both the enclosing named capture and each branch’s named capture when the group is surrounded by CRLF delimiters. The normal and portable Pascal harnesses passed. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/7c3683c206d9ad7b81af81dc59a694df2ebfecef).

- Global multiline String Template replacements retain branch-specific named captures when nested variable-width alternatives have shared CRLF prefixes and suffixes. The normal and portable Pascal harnesses passed. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/b63bdda40723117dbe8b289630659d67677453e6).

- Global multiline String Template replacements retain branch-specific named captures when nested variable-width alternatives follow a shared literal newline prefix. The normal and portable Pascal harnesses passed. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/a5cd3a12027050a5f6ca16dfbcf93ae2ae3f5c20).

- Global multiline String Template replacements retain branch-specific named captures when nested variable-width alternatives share a literal newline suffix. The normal and portable Pascal harnesses passed. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/43b9a9754ba8907914db60bf6c25d92a6808712d).

- A String Template regression verifies that a lazy range with 1,200 required nullable iterations clears both the enclosing and nested captures when the final required iteration is empty. The normal and portable Pascal harnesses passed. The shared macOS WebKit test passed on minicards and opened cards in both apps. [Shared test](https://github.com/wekan/weddy/commit/5724d403b894be5f949db07a2ffe95c3fa17c847).

- The minicard Planning Poker badge identifies the viewer’s participation in its accessible label while keeping the ballot value private. The linked SQLite HTTP suite verified the cue in active and closed rounds.

- Minicard vote badges identify the viewer’s own vote in their accessible label using the translated Me label. The linked SQLite HTTP suite verified both voting directions.

- Viewers who cannot edit card completion see a translated Completed badge when the board enables completion on minicards. The linked SQLite HTTP suite verified the status for a Worker.

- When a card has one comment, its minicard comment count badge exposes the tooltip preview as an accessible description. The linked SQLite HTTP suite verified the preview and count.

- The compact minicard description badge exposes its tooltip text as an accessible description. The linked SQLite HTTP suite verified the accessible name and description.

- Minicard avatars appear in groups with translated Members and Assignees labels for assistive technology. The linked SQLite HTTP suite verified both group labels and their board visibility settings.

- Minicard creator avatars are grouped under the translated Creator label for assistive technology. The linked SQLite HTTP suite verified the accessible label.

- Minicards expose the translated Parent card label and the displayed parent name or path to assistive technology. The linked SQLite HTTP suite verified both placements.

- Minicard attachment names expose the translated Attachments label and filename to assistive technology. The linked SQLite HTTP suite verified the accessible name.

- Nonempty minicard checklists display and announce 0% progress before any item is finished. The linked SQLite HTTP suite verified the accessible progress value.

- Minicard checklist due dates expose the translated Due label and displayed date to assistive technology. The linked SQLite HTTP suite verified the accessible label and board visibility setting.

- Minicard checklist fold controls include the checklist title in their accessible name. The linked SQLite HTTP suite verified the Expand and Collapse labels.

- Activity Recovery commands apply the same saved-state checks as the report. The FerretDB-format regression verified that malformed controls return a conflict and remain untouched. The linked SQLite HTTP view suite passed.

- Activity Recovery marks malformed pause, cancellation, and revision data as invalid and hides the affected controls. The FerretDB-format regression and linked SQLite HTTP view suite passed.

- Activity Recovery reports a saved plan without a recipient list as inconsistent, even when its checksum matches. The FerretDB-format regression and linked SQLite HTTP view suite passed.

- Activity Recovery marks a pending intent invalid and hides its controls if the saved activity snapshot no longer matches its digest. The FerretDB-format regression and linked SQLite HTTP view suite passed.

- Activity Recovery checks the saved recipient plan checksum before reporting an intent as pending delivery. A FerretDB-format regression verified that a valid plan is pending and that a checksum mismatch is reported as inconsistent. The linked SQLite HTTP view suite also passed.

- The HTTP view tests open the local tenant database directly, avoiding a race with server cleanup of temporary directories. The full HTTP view suite passed with both linked and CLI SQLite.

- The minicard fold control hides its decorative caret from assistive technology. The linked SQLite HTTP suite verified the collapsed state and its accessible label.

- Minicard links to cards expose the destination card title in their tooltip and accessible label. The linked SQLite HTTP suite passed.

- Minicard links to boards expose the destination board name in their tooltip and accessible label. The linked SQLite HTTP suite passed.

- The minicard Planning Poker badge announces the question and includes the estimate when the round has ended. The linked SQLite HTTP suite verified both round states and escaped question text.

- Minicard labels expose their names to assistive technology when visible label text is hidden. The linked SQLite HTTP suite verified the accessible name and its HTML escaping.

- Minicard custom checkbox badges expose the field name and translated Yes or No state to assistive technology. The linked SQLite HTTP suite verified both states and checked that markup in the field name is escaped.

- The minicard work item type badge exposes its translated label and displayed value to assistive technology. The linked SQLite HTTP suite verified the label and the board visibility setting.

- Minicards expose translated labels for card numbers and sorting numbers to assistive technology. The linked SQLite HTTP suite passed.

- Minicard requester and assigner badges expose translated group labels. Initials-only avatars expose the person’s name to assistive technology. The linked SQLite HTTP suite passed.

- Minicard list and swimlane names expose their translated context to assistive technology. The linked SQLite view suite passed.

- Minicard locations and last activity expose their translated names and displayed values to assistive technology. The linked SQLite view suite passed.

- Minicard dates expose the translated field name and displayed date to assistive technology. The linked SQLite view suite verified editable and read-only due dates.

- The minicard text note badge exposes its translated name and count to assistive technology. The macOS WebKit regression passed.

- The linked SQLite view suite verifies the accessible labels for Flowtime interruptions and completed Pomodoros.

- Minicard time badges expose time spent, overtime, Flowtime interruptions and completed Pomodoros to assistive technology. The linked SQLite view suite passed and verified the overtime label.

- Minicards expose translated blocked reasons, class of service, MoSCoW priority and WSJF scores to assistive technology. The linked SQLite view suite passed.

- The minicard completion action exposes the translated Mark as complete or Mark as incomplete label to assistive technology. The linked SQLite view suite passed.

- The minicard forecast badge exposes the forecast probabilities and dates to assistive technology. The linked SQLite view suite passed.

- The minicard At risk badge exposes its translated label and reason to assistive technology. The linked SQLite view suite passed.

- The minicard subtask badge exposes its translated name and completed and total counts to assistive technology. The linked SQLite view suite passed.

- The minicard checklist badge exposes its translated name and completed and total counts to assistive technology. The linked SQLite view suite passed.

- The minicard attachment badge exposes its translated name and count to assistive technology. The linked SQLite view suite passed.

- The minicard comment badge exposes its translated name and count to assistive technology while retaining its tooltip. The linked SQLite view suite passed.

- The minicard vote badge exposes its question and translated totals for and against. The linked SQLite view suite passed.

- The Planning Poker minicard badge exposes its translated name and completed estimate. The linked SQLite view suite verified the accessible name before and after voting ends.

- The minicard dependency badge exposes its translated name and count to assistive technology. The linked SQLite view suite passed.

- Minicard stickers expose their names to assistive technology while retaining tooltips. The linked SQLite view suite passed.

- The minicard description badge has a translated accessible name and its decorative icon is hidden from assistive technology. The linked SQLite view suite passed and verified that showing the full description hides the badge.

- The linked SQLite HTTP suite verifies that adding a member from People to an organization or team with propagation enabled grants board access once. The same suite verifies that removing the member revokes the selected group grant.

- All four shared group-sync cases passed in macOS WebKit. Repeated team sync preserves legacy scalar entries alongside manually assigned memberships. [Shared test](https://github.com/wekan/weddy/commit/030f2457478e1953ae27449621ed3b98a988b99d).

- Board membership propagation tolerates older organization and team links containing scalar entries. The linked SQLite HTTP suite verified that valid memberships still grant access and that propagation preserves the original links on boards and users.

- People panel membership changes handle older organization and team arrays containing scalar values alongside membership objects. The linked SQLite HTTP suite verified that removing the chosen group preserves legacy entries and exact BSON integer values.

- The linked SQLite HTTP suite verifies that removing an organization or team member drops board membership when that group supplied the only grant, and preserves direct read-only membership and grants through other groups.

- Site administrators can remove organization and team members from People. Removing a member revokes the selected group’s board grant while preserving direct access and grants through other groups. The linked SQLite HTTP suite passed.

- The People panel lists member usernames under each organization and team. The linked SQLite HTTP suite verified that both lists show newly added members.

- Site administrators can add existing users to organizations and teams by username from the People panel. The linked SQLite HTTP suite verified both forms, rejection of unknown users and duplicate-free repeated submissions.

- Site administrators can edit organization and team display and short names in the People panel without JavaScript. The linked SQLite HTTP suite verified both renames, preservation of the rest of the group record, and rejection of duplicate short names.

- Site administrators can create organizations and teams from the People panel without JavaScript. The linked SQLite HTTP suite verified creation through both forms, rejection of empty names and duplicate short names, and listing the new records.

- The shared macOS WebKit regression verified that syncing a team preserves a newly synced user’s direct read-only board membership. [Shared test](https://github.com/wekan/weddy/commit/0a225808a7be56af5b9740a123e237f94e08b6f5).

- Repeating a sync for an existing team membership preserves board grants that were removed after the first sync. The shared regression passed on Weddy and WeLite in macOS WebKit. [Shared test](https://github.com/wekan/weddy/commit/e65d3b37448da240c22821ee513a9a0f61dac479).

- All four shared sign-in group method tests passed on macOS WebKit. The new case verifies that syncing an existing team grants board access only to the selected user, preserves existing board members and creates no duplicate grant. [Shared test](https://github.com/wekan/weddy/commit/a4e0509a40947555e6085588fb18ec6f681a70a9).

- WeLite supports the administrator browser method for syncing supplied sign-in groups into organizations and teams. All three shared macOS WebKit tests passed, including idempotent team assignment and rejection of non-admin requests.

- Organization and team REST feature updates now apply board membership grants in the same transaction when propagation is enabled. The linked SQLite HTTP suite verified individual organization updates and bulk team updates, including repeated enabling and preservation of grants after disabling.

- Enabling group membership propagation through the People forms or browser methods adds grants to active group memberships on ordinary boards. Shared macOS WebKit coverage verified repeat organization propagation, direct member preservation, template exclusion and add-only behavior. [Shared test](https://github.com/wekan/weddy/commit/bd6ba039aad33c2d6b8e31e5a4e4f1a93d2a0319).

- The People panel now has Select all and Unselect all controls for shared templates and sign-in synchronization. The linked SQLite HTTP suite verified setting and clearing flags across organizations and teams independently.

- Site administrators can save shared-template and sign-in synchronization flags for individual organizations and teams in the People panel without JavaScript. The linked SQLite HTTP suite verified setting and clearing flags through the forms and reading the stored values back.

- Organization and team browser methods can now set shared templates and sign-in synchronization flags per record or in bulk. Three shared macOS WebKit cases passed. Board membership propagation remains open.

- The shared macOS WebKit test verified that email Recovery retains a recorded pause even when its timestamp and administrator are absent. WeLite also displays the pause in the table. [Shared test](https://github.com/wekan/weddy/commit/cd2e6424b25a84fd67ae66d284df68923ff448d2).

- Activity Recovery explains stale changes and refreshes the report so administrators can act on the current state. The shared macOS WebKit regression passed. [Shared test](https://github.com/wekan/weddy/commit/660a0aa9f6de38a891b76323a27b8e6c5a2abc38).

- Email and activity Recovery reports now have Refresh controls that keep the current search and page. Both shared macOS WebKit cases passed. [Shared tests](https://github.com/wekan/weddy/commit/e8ab301f544228d9826a9d3b91529790be2c2a97).

- Activity Recovery distinguishes an active delivery lease from a revision conflict. The shared WebKit regression verified the busy response and a successful pause after the lease was released. [Shared test](https://github.com/wekan/weddy/commit/902b3eb6bf5299ca4bcb3881574cffbb76e35962).

- Email Recovery explains when an active delivery lease blocks a queue action. The shared WebKit regression verified that an administrator can retry the same resume action after the worker releases the lease. [Shared test](https://github.com/wekan/weddy/commit/c7dd7b5f5e751f0da19fe279546c5b5e3ce727c3).

- Shared macOS WebKit coverage verified that an administrator can resume delivery for a paused recipient with an empty email queue. The row disappears after resuming and the action creates no email job. [Shared test](https://github.com/wekan/weddy/commit/1eb3dca543ff0030eb6cb32f074c10d6157b6bc5).

- Email Recovery shows the last recorded pause, resume, retry or cancellation beside its timestamp. The macOS WebKit regression verified the cancellation label. [Shared test](https://github.com/wekan/weddy/commit/a8e322f11d71db46af5f52e663168a71c683f209).

- The administrator email Recovery method now returns the last recorded queue action alongside the administrator ID and timestamp. All eight Recovery tests passed on macOS WebKit. [Shared test](https://github.com/wekan/weddy/commit/23350cc9541df6bfa281a214185d4497dd015981).

- Email Recovery displays translated delivery failure labels beside their counts. The shared WebKit test verified the permanent rejection label and successful delivery after an admin retry. [Shared test](https://github.com/wekan/weddy/commit/8352a83208faaa9f8dfb72e07e6968faeb480db7).

- Email and activity Recovery reports show translated descriptions and explain when a search has no results. Both shared search and pagination cases passed in macOS WebKit. [Shared tests](https://github.com/wekan/weddy/commit/96cd4e5427391bb19d3e829f7b6bb2c4fcbcea82).

- Email and activity Recovery report links past the end of the filtered results now open the last available page. All eight Recovery cases passed in macOS WebKit. [Shared tests](https://github.com/wekan/weddy/commit/27e1a2fbe657f1b12026040d2f998c979bc3a9f0).

- Bulk cancellation skips intents with active delivery leases before applying the batch limit. The shared WebKit regression verified that these intents stay pending and count toward the remaining total. [Shared test](https://github.com/wekan/weddy/commit/0986d974304d05585131f6a8a94ec45433a1c47e).

- Site admins can cancel pending activity notifications older than a chosen age. Shared macOS WebKit coverage verified that the action compacts an older paused intent, preserves a newer one, reports the result, and rejects non-admin requests. [Shared test](https://github.com/wekan/weddy/commit/9abbc6d4ae2b134840c547c9eccc96c3ed01d9fc).

- Shared macOS WebKit tests verified that site administrators can search the activity notification and email queue Recovery reports and page forward and back through matching rows. [Shared tests](https://github.com/wekan/weddy/commit/f71b53eb704c746b47548182a7d3962b91fef527).

- The shared macOS WebKit test verified that a permanent SMTP rejection stops email delivery until a site administrator clicks Retry failed messages. The worker then delivers the message and clears its queued body. WeLite used Weddy’s SMTP worker with the shared SQLite queue. This verifies delivery of queued messages when the companion worker is configured. [Shared test](https://github.com/wekan/weddy/commit/17d2944d9757bb70b10cc16e0ef4d04eeacdb97e).

- All five shared Recovery cases passed in macOS WebKit on Weddy and WeLite. The activity test verifies pause and resume, rejection of stale revisions, compaction of cancelled intents and their plans, safe cancellation replay, and rejection of resume after cancellation. [Shared test](https://github.com/wekan/weddy/commit/12b24d3d847475aa53c4c70e075b8895c44d28e3).

- All four shared Recovery cases passed in macOS WebKit without retries on Weddy and WeLite. The added queue test verifies retry preserves lifetime attempts, resets cycle attempts, and records the retry request. Cancellation removes the queued payload, preserves newer mail, and can be replayed safely. [Shared test](https://github.com/wekan/weddy/commit/ba8759603df9247342afd576a90175f0ad096a0b).

- The shared compact email cancellation regression passed without retries on Weddy and WeLite in macOS WebKit. It verifies successful replay, rejection of the same request ID for a different action, and preservation of newer queued mail. [Shared test](https://github.com/wekan/weddy/commit/b8cc5ae5362b0ace9fd62afdba837939948f6f76).

- Email Recovery recognizes compact command receipts written by Weddy. A focused macOS WebKit test verified that replaying a completed compacted cancellation leaves newer mail queued and rejects using the same request ID for a different action.

- Site admins can retry failed email jobs or cancel queued messages from Recovery. A focused macOS WebKit test with linked SQLite verified retry counter handling, cancellation confirmation, payload removal, preservation of mail beyond the command cutoff, and idempotent replay.

- Site admins can pause and resume recipient queues from the HTML5 Recovery page. The focused macOS WebKit test with linked SQLite verified that each button updates to reflect the saved state and resuming brings forward the next delivery attempt.

- The HTML5 email Recovery method supports pausing and resuming a recipient queue with transactional command receipts. A focused macOS WebKit test using CLI SQLite verified replay, rejection of request ID reuse with a different action, rescheduling pending mail on resume, and denial for ordinary users.

- Activity Recovery verifies the captured activity digest before writing cancellation receipts. The focused macOS WebKit test rejected a changed snapshot without writing a control or plan receipt, then verified successful cancellation after restoring the snapshot.

- Activity Recovery cancellation compacts a stored recipient plan into a receipt in the same transaction as the activity intent and control updates. When no plan exists, it writes a cancellation receipt. Both focused macOS WebKit cases passed, covering payload removal, checksum preservation, and safe replay.

- Activity Recovery cancellation replaces the pending intent payload with a compact receipt in the same transaction as the control update. A focused macOS WebKit test verified preserved identifiers and timestamp, removal of private activity text, and idempotent replay.

- Site admins can confirm activity cancellation from the HTML5 Recovery page. The focused macOS WebKit test verified that dismissing the prompt preserves the intent, confirming it records cancellation, replay returns the same revision, and later resume is rejected.

- Site admins can pause and resume activity notification delivery from the HTML5 Recovery page. The focused macOS WebKit test verified that the row switches between Pause delivery and Resume delivery and that both clicks persist the next control revision.

- The HTML5 activity Recovery method supports pausing and resuming a pending intent. A focused macOS WebKit test verified revision increments, idempotent replay, rejection of stale revisions and active leases, and denial for ordinary users.

- The shared Recovery report test passed on both apps in macOS WebKit without retries. It verifies that a pending intent with an unsupported version is marked invalid, valid orphan intents report missing source activity, and neither can be retried. [Shared test](https://github.com/wekan/weddy/commit/35683873fa10622923425615bdf9bc1759894664).

- Activity Recovery checks pending intent identity, version, writer metadata, and digest format before classifying a row. The shared macOS WebKit suite passed both report cases, including correct missing-activity status for valid pending intents.

- Both shared read-only Recovery summary cases passed in macOS WebKit without retries on Weddy and WeLite. The regular manifests now cover literal search, final-page clamping, CSV downloads, omission of message content, and rejection of ordinary users. [Shared tests](https://github.com/wekan/weddy/commit/e09fb3f3f02a44e0c5de2ca58c0102e11b60897b).

- The HTML5 activity notification and email Recovery report methods return paginated summaries to site admins. A focused macOS WebKit test verified literal search, final-page clamping, invalid page rejection, ordinary-user denial, and omission of message content.

- Activity notification Recovery checks the stored activity digest and compares plan metadata to the pending intent. A focused macOS WebKit test passed for changed activities, inconsistent plans, and activities waiting for a plan. The matching CSV statuses omit checksums.

- Activity notification Recovery distinguishes missing source activities from active delivery reservations. The focused macOS WebKit test passed for both status labels and matching CSV values.

- Recovery shows searchable and paginated summaries for email recipients and pending activity notifications, using the same rows as the CSV downloads. A focused macOS WebKit check verified literal email recipient search, forward and back pagination across 14 recipients, and admin-only CSV access.

- Site admins can download activity notification and email queue CSV summaries from Recovery. Both exports omit message content and respect the global export switch. Two focused macOS WebKit checks passed for summary fields, queued and paused recipients, safe failure counts and rejection of ordinary users. Interactive queue controls and detailed activity recovery statuses remain open.

- Scrum planning transfers honor the global import switch for previews and imports into an existing board. The English macOS WebKit regression passed on both apps without retries. It verifies no sprint or release is written while imports are disabled, and reimporting the same planning data after enabling imports creates each record once.

- Site admins can download an aggregate CSV from Admin Panel / Problems / Password length. It reports account and login counts and observation times for short and fixed passwords. The shared macOS WebKit test passed on both apps and verified that account identifiers are absent and an ordinary user is denied. The shared list, swimlane and card CSV scope case also passed on both apps.

- Eight shared import and export audit cases passed in macOS WebKit without retries across the initial and focused runs on both apps. The OpenProject hierarchy test now waits for the imported board through the UI and selects the active-board export. It verifies parent links, dependency direction, and selected export fields. The audit also covers comments, checklists and card fields in six import formats and Jira export field selection. [Shared test](https://github.com/wekan/weddy/commit/0b770573fb432596146ea65b5464cd229cd0908f).

- Site admins can set separate defaults for member full names beside avatars on cards and minicards. Board admins can override each default in Card Settings. All four shared Card Settings cases passed without retries in macOS WebKit on both apps, including live name updates and an explicit board override of the site default.

- The macOS WebKit baseline failure for closed GitLab iterations is resolved. The shared test accepts both report phrasings and verifies that the report explains the missing commitment and close snapshots, no sprint is created, and the supported milestone still imports. All eight GitLab Scrum cases passed without retries on both apps. [Shared test](https://github.com/wekan/weddy/commit/49b90cc).

- Four shared Jira and OpenProject import/export cases passed in macOS WebKit without retries on both apps. They verified board JSON round trips, selected work-package fields, and separate same-name date and datetime fields. Weddy now excludes source author paths when People is deselected and imports scoped update timestamps only with Dates selected.

- The shared date-format cascade passed in macOS WebKit on Weddy and WeLite without retries. The test verifies global, board and member overrides through their settings controls, rejection of unauthorized and invalid changes, and preservation of the stored due date. It also checks alignment of the member override status in both states. [Shared test](https://github.com/wekan/weddy/commit/a01de28).

- Both shared card-comment scope cases passed without retries in macOS WebKit on Weddy and WeLite. Opening a card shows its stored comment once, and a comment carrying another board ID stays out even when it references the same card. [Shared tests](https://github.com/wekan/weddy/commit/ebf81faa9156821460b05c17543399fcf2298867).

- Card dependency edits accept an explicit empty field as a reset to its default and return WeKan-compatible validation errors. The Board Settings auto-archive label sits above the days input. The focused macOS WebKit run passed dependency CRUD, unauthenticated rejection, and the English auto-archive setting case without retries.

- Three shared card drag regressions passed in macOS WebKit without retries on Weddy and WeLite. Dragging near the bottom scrolls a long list and accepts the drop (#761), dragging away from edges preserves the lane and board scroll positions (#6558), and expanded lists accept and release cards after repeated collapse and reload (#6705). [Shared tests](https://github.com/wekan/weddy/commit/d082141).

- All three shared swimlane list-header tests passed in macOS WebKit without retries on Weddy and WeLite. They verified that the first swimlane shows the shared desktop header row, cards stay in their own swimlane, scrolling stays synchronized, and disabling the setting restores separate lists and scrolling. [Shared test](https://github.com/wekan/weddy/commit/b1eda75cb15d4cebd712da3beda56ca7e6a6ce1c).

- Shared FerretDB HTTP field-policy tests passed on macOS with linked and CLI SQLite. They verified API card-response redaction, null and missing value positions, editor, read-only, inactive and global-admin boundaries, and rollback when policy, membership or source changes during a write. The fixtures also checked fail-closed handling of malformed BSON flags and position preservation across 70 fields. The focused CLI run bypasses the snapshot fixture used by the full suite.

- Excel table exports include the selected custom-field columns and values. All five shared macOS WebKit tests passed without retries, including field exclusion, private-board access, and deleted-board handling. [Shared tests](https://github.com/wekan/weddy/commit/f09e3eea14ebdec65c385231257301f4aec0a5b4).

- The shared board menu Excel test passed in macOS WebKit without retries. It verifies an XLSX attachment and a plain-text 404 without a download header after the board is deleted. [Shared test](https://github.com/wekan/weddy/commit/80772c28a6c6d5b84dd8ab74fc08582b9c580522).

- The same-board mirror label test passed three consecutive times without retries in macOS WebKit. It adds a label through the source card editor, verifies it appears on the mirror, and removes it through the mirror editor. [Shared test](https://github.com/wekan/weddy/commit/01fbc50c331d3b160f96a7bf8bd596eb2f120fcd).

- All three shared Office attachment tests passed without retries in macOS WebKit with the viewer assets staged. Uploaded DOCX, XLSX, and PPTX files opened in the Office overlay.

- The global search and board import icons render in the board header. All 12 shared Chromium viewport cases passed without retries, checking header visibility and horizontal overflow from phone to large touchscreen layouts.

- With desktop drag handles disabled, the open-card caret supports mouse and touch dragging while a tap still collapses the card. All three shared Chromium window-drag tests passed without retries, including handle mode and popup dragging. [Weddy change](https://github.com/wekan/caddy-wekan-plugin/commit/b7359601a37bbbedc2ec9ec37672fe96f8501168).

- Card Settings inline menu buttons sit clear of the pane scrollbar and popup resize grip. The shared macOS WebKit test verified opening and closing the panel by pointer, switching sections, and dismissing the panel with Escape. All 11 Card Settings section tests passed without retries, including reordering, responsive panes, resizing, and inline custom fields. [Weddy change](https://github.com/wekan/caddy-wekan-plugin/commit/f9cfafb11ce81f2b96312ea64c1ae4b3d9a449c0).

- The shared Card Settings section parity case passed in macOS WebKit without retries. With all fields enabled, it verifies that the rendered card includes Scrum and follows the Card Settings pane's section order.

- The shared due-date filter test passed in macOS WebKit without retries. It verifies that Due today returns the card dated today, No due date includes both null and missing dates, and Overdue uses the current time. [Shared test](https://github.com/wekan/weddy/commit/658aedb0d044afe77751d17e62dc7b2b11325f99).

- The shared Latin due-date filter test passed in macOS WebKit without retries and is enabled in the regular test selection. It verifies the labels for undated cards and cards due today, and that choosing one clears the other. [Shared test](https://github.com/wekan/weddy/commit/8c23614962e099b0c107bd7db7eba59260bc43f4).

- The shared checklist copy test passed in macOS WebKit without retries and is enabled in the regular test selection. On a destination board with more than 500 cards, the picker shows only cards in the chosen list and copies the checklist once to the selected card. [Shared test](https://github.com/wekan/weddy/commit/f4d57068babb73e3c4820aa7e23d30e4f7416cb2).

- Both shared checklist text selection cases passed in macOS WebKit without retries and are enabled in the regular test selection. A selection anchored inside the checklist keeps the card open on an outside click, and a plain outside click closes it. [Shared tests](https://github.com/wekan/weddy/commit/da1ec03f53cf9769196bdd3402fe8f55b284c048).

- The shared rename notification test passed in macOS WebKit without retries. Renaming a board, list, or swimlane notified the board watcher once, and submitting the same title again sent no duplicate notification. [Shared test](https://github.com/wekan/weddy/commit/1282f428fcb0144ec82742e6cad08a848a3f2cd3).

- Both shared custom-field notification tests passed in macOS WebKit without retries. They verified that setting and clearing a value through HTML5 or REST notifies the watcher once per change, and that REST rejects an unauthorized write to an admin-only field. [Shared tests](https://github.com/wekan/weddy/commit/1aec2ab9c8e74eb0010234d79a5d418b2daa09ad).

- Eight shared REST notification tests passed in macOS WebKit without retries. They verified notifications for moves within and across boards and for title, description, received, start, due, and end date changes. [Shared tests](https://github.com/wekan/weddy/commit/63ceb0ba32cea38c17df86eb379274c5cb21a151).

- The shared linked-board composer test passed in macOS WebKit without retries. Both submit controls leave exactly one linked-board card in the destination list and swimlane. [Shared test](https://github.com/wekan/weddy/commit/0229116936682ec865cbce08f67581d25bc13b53).

- All four shared REST smoke tests passed without retries. They verified sign-in, listing boards, lists and cards, card creation, editing and deletion using the current revision, and rejection of missing, invalid and unrelated credentials. [Shared tests](https://github.com/wekan/weddy/commit/f682a453b03825e823f025ea665c7a3cd8404bb3).

- The shared external export-menu audit passed in macOS WebKit without retries. It checked the offered downloads and rejection of an unrelated user, including opening the Trello ZIP and verifying the card in its board JSON. [Shared test](https://github.com/wekan/weddy/commit/ffac3f0bb6517b355072f8b9848029aada50b58d).

- The shared checklist suite passed all six cases in macOS WebKit without retries across the full and focused runs. The export case verified that JSON includes only the selected checklist and its items and that the Excel and PDF links carry the same checklist scope. [Shared tests](https://github.com/wekan/weddy/commit/892019a08d1c31058efba8376151bd4f99ae5e3c).

- Three shared due-date shortcut tests passed in macOS WebKit without retries. They verified that hovering a minicard honors the keyboard shortcut preference and that pressing D during card navigation opens the correct editor after the response. [Shared tests](https://github.com/wekan/weddy/commit/af8f35832904aa18b0d2441e0772b23dc3f3001d).

- The shared date-format test passed in macOS WebKit without retries. It verified global, board, and member precedence, guest board formatting, and alignment of the member override status in both states. [Shared test](https://github.com/wekan/weddy/commit/a01de2871084654ad04e23229019f6cb835be0ac).

- The shared GitLab import test passed in macOS WebKit without retries. The import reported the missing commitment and close snapshots, skipped the closed iteration, and preserved the release without assigning the card to a sprint. [Shared test](https://github.com/wekan/weddy/commit/3f2b8895a32260750f68ed9186a6690006b3590c).

- Both shared #6430 card drag tests passed in macOS WebKit without retries. They paused the move request and verified that a cross-list drop immediately fills the target and that reordering within a list shows the card only at its new position.

- Both opened-card checklist reorder tests passed in macOS WebKit without retries. They verified that a third-position drop follows the placeholder and retains its saved order after reload, with desktop drag handles enabled and disabled. [Shared tests](https://github.com/wekan/weddy/commit/a2eb445f08ec44ad7d5c1d56543766f5db479582).

- Both shared Board Settings reorder tests passed in macOS WebKit without retries. They verified dragging and arrow-key reordering in Card and Board View settings, including separate card and minicard order and the desktop drag-handle preference. [Shared tests](https://github.com/wekan/weddy/commit/6cece6ef061978e2faa567aa6ed6f60d9407da99).

- The shared sign-in accessibility test passed three consecutive times without retries in macOS WebKit. It verified that Option-Tab reaches the password visibility button and that Enter and Space toggle visibility without submitting the form.

- Scoped reimport of a portable Jira export preserves card titles. The shared Jira round-trip test passed in macOS WebKit without retries and verified boolean list split settings, threaded comments and their reactions, and the remapped split-list reference. [Change](https://github.com/wekan/welite/commit/a9ed5e8dec3931330c07c52d87fa64ed86f0a220).

- Both shared multiple-release tests passed in macOS WebKit without retries. They verified Product Backlog and card-details edits, per-release counts, History undo and redo, and editing cards with legacy single-release data. [Shared tests](https://github.com/wekan/weddy/commit/5bf13bb15e4463c6d5aed2fb2ebb3aae104ccd10).

- The shared Pivotal Tracker CSV audit passed in macOS WebKit without retries. It verified that export retains the source iteration number and dates and leaves the iteration blank for a finished story without an imported sprint. [Shared test](https://github.com/wekan/weddy/commit/9fd526e525c26a1f7307a5cfb5744a8024f83a17).

- The shared Linear CSV audit passed on macOS WebKit without retries. It verified that export retains the source cycle number, names the invalid start date in the import report, preserves the valid end date, and omits both dates for a reversed range. [Shared test](https://github.com/wekan/weddy/commit/28ecaf3502c1fd8c66499ea706e18e02b88a4828).

- Two shared export-menu audits passed in macOS WebKit without retries. They verified that external formats export active-board content, reject unrelated users, and that Jira exports honor the selected issue fields. [Shared tests](https://github.com/wekan/weddy/commit/28d3f16123fca6f972eab9c6c019db52a776a7b9).

- The shared macOS WebKit test verified that a Trello ZIP with two boards shows a link to each imported board and that each board exports only its own bytes for a same-named attachment. [Shared test](https://github.com/wekan/weddy/commit/b2dd1020b783026505db4ea7d92c106441479840).

- The shared Jira and OpenProject UI import audits passed in macOS WebKit without retries. They verified imported comments, Jira checklist items and creator metadata, and OpenProject custom-field values including the selected dropdown label. [Shared test](https://github.com/wekan/weddy/commit/091e8db58a0976b8c4cb177f40e9e9a6b24fba86).

- OpenProject imports can index top-level and embedded sprint and version records without an access violation. The macOS WebKit round trip verified card hierarchy, a single correctly directed blocking relation, and the fixture’s planning metadata. [Shared test](https://github.com/wekan/weddy/commit/764ec086bb3785ebf23dc221bbaff4f8de8dfd68).

- The shared macOS WebKit regression verified that Jira status names matching JavaScript object properties appear as visible list titles and preserve their Scrum categories. It also checked that the valid issue dependency survives import and unmatched issue references are omitted. [Shared test fix](https://github.com/wekan/wekan/commit/eff52c6780f1b5b345afa4a1753501fdaed2769f).

- All seven shared CSV export tests passed in macOS WebKit without retries. They verified public and private column selection across comma, semicolon, and tab delimiters, private-board access checks, and scoped rows from the export menu. [Shared spec](https://github.com/wekan/weddy/commit/199b589).

- CSV exports can target a list, swimlane, or card. The shared macOS WebKit test verified the selected rows, rejection of an empty scope, the intersection of card and list filters, and the CSV returned by the list export menu. [Weddy change](https://github.com/wekan/caddy-wekan-plugin/commit/ae25e45cda16bfc0b59b1008523d56d672ab6220).

- All 26 shared submit-on-Enter tests passed in macOS WebKit without retries. The tests covered both preference values in 12 editors, IME composition, and changing the shortcut in Member Settings without a page reload. [Shared spec](https://github.com/wekan/weddy/commit/37c9772).

- The shared macOS WebKit tests verified the add-swimlane editor with submit-on-Enter enabled and disabled, including newline entry, IME composition, and saving with the configured shortcut. [Shared test fix](https://github.com/wekan/wekan/commit/2e4d57728519c60fe80878e07622ad43a966f911).

- On live FerretDB, a card response redacts a malformed custom-field metadata batch and still reads its checklists in the same SQLite snapshot. The focused HTTP suite passed on macOS with linked and CLI SQLite, covering corrupt metadata, unchanged stored data, denied writes, and field positions across a 70-field batch.

- Card Settings reserves scrollbar space in each pane. Nine focused macOS WebKit pointer cases passed without retries across Kurdish, Samoan, and South African Zulu. [Weddy change](https://github.com/wekan/caddy-wekan-plugin/commit/fca17468ba7e99d3ff2233f7eee720bd7c0a3d59).

- WeLite passed all 70 shared board drag-settings tests in macOS WebKit on linked SQLite, without retries. The suite covered 67 locales, board permissions, and checklist dragging with desktop handles enabled and disabled. [Shared spec](https://github.com/wekan/weddy/commit/c5b3020).

- The shared macOS WebKit tests verified that disabled checklist items stay in order on minicards and opened cards, with desktop drag handles enabled or disabled. Re-enabling dragging restored reordering in the opened card. [Shared test](https://github.com/wekan/weddy/commit/c5b3020).

- The shared board drag settings suite passed all 70 cases in macOS WebKit without retries. It verifies translated labels and independent settings persistence across 67 locales, rejects unauthorized changes and drag moves when disabled, and checks that disabled checklist items stay in place with or without desktop handles. [Shared tests](https://github.com/wekan/weddy/commit/c5b3020).

- The shared macOS WebKit regression verified that Escape closes the inline list composer both before and after creating a list. The test targets the composer directly so that hidden rename fields cannot intercept its assertions. [Shared test fix](https://github.com/wekan/wekan/commit/23c449dd7bdfc1e599139755f2396837652e7efb).

- The shared card drag-sort spec passed all nine applicable tests in macOS WebKit. The tenth test uses Chromium touch emulation and passed separately in macOS Chromium, verifying that a fast touch drag moves the card without opening it. [Shared spec](https://github.com/wekan/weddy/blob/d0821413d6ac99ba299e92c2139ed7ca20d62604/tests/wekan/tests/playwright/specs/37-card-drag-sort.e2e.js).

- The shared macOS WebKit regression verified that dragging a card away from the board edges leaves the lane, board canvas and page scroll positions unchanged. [Shared test](https://github.com/wekan/weddy/commit/d0821413d6ac99ba299e92c2139ed7ca20d62604).

- The shared macOS WebKit regression verified that cards can be moved into and out of a reopened list after repeated collapses and reloads. Both moves were verified in stored card data. [Shared test](https://github.com/wekan/weddy/commit/b072fc1).

- The shared macOS WebKit tests held the card move request open and verified that the card appeared exactly once in its destination, both across lists and when reordering within a list. The tests also verified the saved order after releasing the request. [Shared test](https://github.com/wekan/wekan/commit/9d9761dd499cbc2297ceea3abac477857cb60ba3).

- Dragging a card to the visible edge of a long board scrolls the active container. The shared macOS WebKit regression verified scrolling and a saved card reorder.

- WeLite renders one hidden attachment viewer per board, with named native controls for closing the viewer and moving between attachments. The shared viewer audit and PDF navigation regression passed in macOS WebKit on linked SQLite.

- The shared sign-in audit passed in macOS WebKit. Option-Tab reaches the password visibility button, and Enter and Space toggle visibility without submitting or clearing the password. [Shared test fix](https://github.com/wekan/wekan/commit/e7b885ffa039d476f8975ff035be6c0f54461be0).

- WeLite’s HTML5 attachment viewer opens the original PDF from its gallery tile. The shared macOS WebKit regression on linked SQLite verified previous and next navigation, replacement of the native PDF object, and reopening after close.

- WeLite’s HTML5 attachment overlay creates the native PDF viewer on demand and removes it when the overlay closes. The shared macOS WebKit test passed on linked SQLite.

- WeLite's HTML5 sign-up test passed on macOS WebKit with linked SQLite. It verified that Option-Tab reaches both password visibility buttons, Space and Enter toggle visibility without submitting, and Enter in the confirmation field creates the account. [Shared test fix](https://github.com/wekan/wekan/commit/240975a427305c18fb1ad0670f761ec7d2988e8e).

- The focused live custom-field definition suite passed on macOS with CLI SQLite and FerretDB. It verified settings creation through JSON and form requests, atomic definition updates, Jira and UTF-16 validation, dropdown order and BSON preservation, and export and reimport with OpenProject metadata. It also checked rollback after write failures and permission revocation.

- The focused live custom-field lifecycle suite passed with macOS CLI SQLite. It verified that JSON null clears a stored value, definition deletion removes scoped values and activities while retaining siblings, and a failed deletion rolls back. Multi-board mutations require permission on every associated board.

- The focused live relation-scope fixture passed with macOS CLI SQLite. It verified that selections distinguish typed keys from lookalikes, preserve null/default dependencies and BSON, reject duplicate shadows, and roll back relation epoch changes.

- The macOS CLI SQLite snapshot regression passed against live FerretDB. An independent WAL writer committed between board and card reads. Clone and export each saw a consistent snapshot, and the original retained the writer’s update.

- Replacing a FerretDB negative zero or NaN with a finite number keeps its BSON double type and removes the old special bits. The SJSON suite passed against the FerretDB oracle and both SQLite backends. The live root suite also verified that a BSON client reads the replacement as a double on both backends.

- The SJSON regression verifies that updating another field preserves negative-zero and NaN bits exactly, and rejects malformed or mismatched double metadata. The FerretDB oracle and linked and CLI SQLite tests passed.

- The SJSON and live FerretDB root tests report an unsupported SQLite CLI before building fixtures. Both diagnosed macOS system SQLite’s disabled extension loading, and the SJSON suite passed with the extension-enabled CLI.

- The complete live shared HTTP suite passed on macOS with linked SQLite. The clone fixture verifies that copied lists receive a fresh List Sync identity while preserving the original and the expected typed data, references and attachment bytes.

- Live shared HTTP tests verify board label creation and bulk label edits, revision-aware custom field updates, rejection of unattached fields and rollback after a failed write. The linked SQLite run also passed escaped custom field path and typed export checks.

- The live shared HTTP fixture now compares canonical paths and reads card revisions before testing REST updates. On linked SQLite, the suite passed assignment normalization, date handling and atomic validation checks. Subsequent linked checks passed REST sort-zero rendering, bulk card placement and typed list WIP updates with current revisions.

- The complete live FerretDB root and SJSON suites passed on macOS with linked SQLite and the extension-enabled SQLite CLI. Coverage includes board-label rename with its optional Jira component field, typed document round trips, floating-point bits, relation cascades and rollback.

- Live FerretDB fixtures now verify that String Template inserts and first writes into null or missing values store BSON arrays of strings. These checks passed on linked SQLite.

- WeLite accepts FerretDB double metadata for negative zero and NaN payloads when the bits match the stored value. The FerretDB oracle and linked SQLite tests passed, and the live root suite passed the board update that previously failed before reaching a separate String Template storage mismatch.

- The HTML4 sign-in and registration language picker caps its width at the available space. The macOS embedded HTTP suite verified the width rule on linked and CLI SQLite. macOS WebKit verified that the sign-in and local registration pickers fit at 320 by 480 and switch from Arabic to Finnish with JavaScript disabled and no cookies on both backends.

- HTML5 language menu labels identify their own language and reading direction. The macOS embedded suite verified Afrikaans and Arabic labels on linked and CLI SQLite. The [shared browser tests](https://github.com/wekan/weddy/commit/55e5f2dd15a14284fceaf0a7da7eb07ff37a1b1f) verified Brazilian English, Hebrew and Afrikaans labels in both menu directions in macOS WebKit and Chromium.

- HTML4 authentication language picker options identify the language and reading direction of each label. The macOS embedded suite verified Afrikaans, Arabic and Finnish option markup and document direction on both SQLite backends.

- Read-only language picker options use hyphenated HTML language tags while retaining their catalog IDs for form submissions. The HTTP suite verified Afrikaans for South Africa on linked and CLI SQLite.

- The read-only board index regression verifies the Acehnese missing-database message, HTTP 404 status and selected left-to-right language option on linked and CLI SQLite.

- The macOS embedded HTTP suite verified the Acehnese catalog bytes, sign-in label, page direction and four localized 404 routes on linked and CLI SQLite.

- Verified that all 3,202 shared Acehnese strings match WeKan’s catalog. The Acehnese regression now checks all nine legacy prose keys for English fallback and continues to verify placeholders across the catalog.

- The expanded read-only workflow passed in macOS Chromium at 320 by 480 on linked and CLI SQLite with JavaScript disabled and no cookies. It verifies heading alignment after language switches and keeps missing avatar, export attachment and file preview requests on the same records with HTTP 404.

- Read-only card attachment tables align the Name, Type, Size and File headings with the page language. The HTTP suite verified right alignment in Arabic and left alignment in English with both SQLite backends. macOS WebKit verified all four rendered headings after switching languages at 320 by 480 with JavaScript disabled and no cookies.

- The read-only board index aligns all six column headings with the page language. The HTTP suite verified right alignment in Arabic and left alignment in English with both SQLite backends. macOS WebKit verified all six headings after switching languages at 320 by 480 with JavaScript disabled and no cookies.

- The read-only domain overview aligns all nine column headings with the page language. The macOS embedded HTTP suite verified right alignment in Arabic and left alignment in Finnish on linked and CLI SQLite. macOS WebKit verified all nine headings after switching from Arabic to English at 320 by 480 with JavaScript disabled and no cookies.

- Missing read-only file previews and downloads offer a language picker. The HTTP suite verified that Arabic and English 404 previews preserve the file selection and preview mode on both SQLite backends. macOS WebKit submitted the picker at 320 by 480 with JavaScript disabled and no cookies.

- Missing attachments in read-only board exports offer a language picker that preserves the archive, card and filename. The HTTP suite verified Arabic and English 404 responses for a filename containing an ampersand on both SQLite backends. macOS WebKit submitted the picker at 320 by 480 with JavaScript disabled and no cookies.

- Missing avatars on read-only data pages offer a language picker that preserves the requested avatar and grain. The HTTP suite verified Arabic and English 404 responses on linked and CLI SQLite. macOS WebKit submitted the picker at 320 by 480 with JavaScript disabled and no cookies, keeping the same avatar, grain and 404 status.

- Read-only exported-board previews align column headings to the right in Arabic and to the left in English. The HTTP suite verified the corner and list headings with both SQLite backends. macOS WebKit verified the rendered headings at 320 by 480 with JavaScript disabled and no cookies.

- The read-only grain board corner heading now follows the page direction along with the list headings. macOS WebKit verified all column headings in Arabic and English at 320 by 480 on both SQLite backends.

- Read-only grain board list headings align with the page language using HTML4 table attributes. The HTTP suite verified right alignment in Arabic and left alignment in English with both SQLite backends. On macOS, WebKit at 320 by 480 and Chromium at 640 by 480 verified the rendered alignment after switching languages with JavaScript disabled.

- The read-only HTTP suite verifies that switching a Unicode-named grain card from Arabic to English changes the document direction and aligns the card’s row headers to the left while preserving its attachment. Arabic row headers align to the right, and the picker still marks the Arabic option as RTL. Both SQLite backends passed.

- The embedded read-only HTTP tests now verify Arabic and Finnish direction on the document itself. An RTL language-picker option can appear inside a Finnish page. Both embedded SQLite builds passed the full macOS HTTP suite.

- Fixed the swimlane archive fixture to read the board ID returned by native WeKan import. The complete HTML4 and HTML5 HTTP suite passed on macOS with both linked and CLI SQLite, including atomic archive and restore.

- The HTML5 view regression verifies that a minicard assignee without an avatar shows initials in the member badge and the escaped full name in its tooltip. The check passed on linked SQLite.

- The HTML5 view regression suite verifies that board admins see Planning Poker setup before a round begins and that ballot controls stay hidden until a round exists. The check passed on linked SQLite.

- Updated the HTML5 view regression suite to check the Planning Poker History estimate label, the missing-label HTTP 404 response, the voting setup form and private vote counts without voter names. These assertions passed on linked SQLite.

- Story and task minicard badges expose their translated names to assistive technology in the HTML5 view. Focused HTTP checks passed with linked and CLI SQLite.

- WeLite and Weddy use whole-spec entries for shared password submission and session invalidation coverage. All three cases passed in WeLite on macOS Chromium after removing redundant per-test selectors.

- The read-only data-folder suite verifies a grain with a wekan.db database inside a three-level wrapper. The fixture includes an unrelated SQLite database that the reader skips. Both SQLite backends open the card and return the expected attachment and avatar bytes. The macOS HTTP suite also passed against live and stopped FerretDB v1 SQLite data and verified that the data folders stayed unchanged.

- The repeatable read-only data-folder browser check accepts WELITE_WKDIR_BROWSER. macOS Chromium passed at 320 by 480 and 640 by 480 with JavaScript disabled and no cookies, covering grain navigation, language switching, text and image previews, downloads and localized error pages on both SQLite backends.

- Read-only language picker options now identify the language and reading direction of each language name. The HTTP and macOS WebKit suites verified the Arabic and English option markup on both SQLite backends.

- The read-only language picker limits its width to the available space. The macOS WebKit suite verified that the Arabic overview picker fits a 320-pixel viewport and still submits language changes with linked and CLI SQLite. The macOS keyboard check used Option-Tab to move from the selector to Apply and Return to submit.

- The data-folder HTTP suite verified that the grain card language picker selects Arabic and preserves a Unicode archive filename with a literal plus sign in the hidden form field. A separate archive with an ampersand in its filename opened correctly and its language form escaped the ampersand.

- The avatar index keeps its language picker when a domain has no readable database. The macOS WebKit suite switched the HTTP 404 page from Arabic to English and kept the domain selected with linked and CLI SQLite.

- The read-only missing attachment detail page offers the language picker. The macOS WebKit suite switched the HTTP 404 page to English and preserved the grain, board, card and attachment selection with both SQLite backends.

- Read-only pages for missing grain boards and cards keep the language picker available. The macOS WebKit suite switched both HTTP 404 pages from Arabic to English while preserving the grain and requested IDs with linked and CLI SQLite.

- The read-only export page now keeps the language picker available when a requested card is missing. The macOS WebKit suite switched the HTTP 404 page to English and verified that the archive and requested card stayed selected on both SQLite backends.

- The read-only archive error page offers a language picker when a requested archive is missing. The macOS WebKit suite switched the error from Arabic to English while preserving a Unicode filename with a plus sign and the HTTP 404 status.

- The read-only board index keeps its language picker available when the selected domain has no readable database. The cookie-free macOS WebKit suite switched the error from Arabic to English, kept the same domain and verified HTTP 404 in both languages on linked and CLI SQLite.

- The read-only avatar index now has a language picker. The cookie-free macOS WebKit suite switched the grain avatar index to Arabic, kept the same archive selected and downloaded a PNG avatar on both SQLite backends.

- Read-only board export previews and exported card details now offer the language picker. The cookie-free macOS WebKit suite switched an exported card to English and confirmed the same archive and card stayed open with both SQLite backends.

- The read-only overview and board index now offer the language picker. The cookie-free macOS WebKit suite switched the overview from Arabic to English and the grain board index back to Arabic, preserving the selected archive with linked and CLI SQLite.

- Read-only board and card pages now offer the language picker. The cookie-free macOS WebKit suite switched languages on both grain pages and verified that the selected board and card stayed open with linked and CLI SQLite.

- Read-only attachment details have a language picker that preserves the selected archive, card and file. The cookie-free macOS WebKit suite switched a grain image detail from Arabic to English with JavaScript disabled on both SQLite backends. The same check switched a local text attachment while preserving its root, domain, database and record IDs.

- Read-only attachment image previews scale to fit the available width. The cookie-free macOS WebKit suite displayed a 1,024-pixel grain PNG within a 320-pixel viewport while preserving its aspect ratio with linked and CLI SQLite. The download returned the same full-resolution PNG bytes as the preview response.

- Read-only attachment text previews wrap long lines while preserving whitespace. The cookie-free macOS WebKit suite displayed a 64 KiB grain text preview within a 320-pixel viewport without horizontal overflow in Arabic and English with linked and CLI SQLite.

- macOS WebKit at 320 by 480 and 640 by 480 followed the Arabic overview into a Unicode-named grain backup, opened its board and card, previewed a text attachment, downloaded the original bytes and loaded an inline PNG preview from a second attachment and verified that it fit within the viewport. Opening the same image detail with the English language parameter kept the grain filename and changed its row headers to left alignment. JavaScript was disabled, the browser held no cookies, and both SQLite backends passed. The data-folder suite can repeat this check when WELITE_WKDIR_PLAYWRIGHT points to a Playwright package with WebKit installed.

- Read-only attachment downloads return HTTP 416 for a zero-length suffix range and report the full file size in Content-Range. The macOS grain suite verified an empty response body with linked and CLI SQLite.

- Read-only board export members and avatars accept HEAD requests. The macOS HTTP suite verified that HEAD returns the full file size and ignores Range for grain attachments, nested grain avatars and board export members with linked and CLI SQLite.

- The read-only attachment endpoint accepts HEAD requests. The macOS HTTP suite verified the full attachment size and byte-range capability headers for a grain download with linked and CLI SQLite. A HEAD request for an inline grain image preview kept the PNG type, inline disposition and full image length.

- Read-only avatar streams now support HTTP byte ranges. The macOS HTTP suite verified that a range request on a nested grain avatar returned the PNG signature and correct Content-Range with linked and CLI SQLite.

- Read-only board export member downloads now support HTTP byte ranges. The macOS HTTP suite verified that a suffix request returned the last five bytes and the correct Content-Range with linked and CLI SQLite. The suite also verified a 16-byte suffix of a 65 MiB member, with the full member size in Content-Range and only 16 bytes in the response.

- Read-only attachment downloads from grain archives now support HTTP byte ranges. The macOS HTTP suite verified partial content for bounded and open-ended ranges that reassembled to the exact original attachment, an out-of-range response and a full download when If-Range cannot be validated, with linked and CLI SQLite. The suite also verified full downloads for unsupported range units, multi-range requests and reversed bounds. A partial download retained the attachment filename and binary content type. A partial JSON download preserved a filename with spaces and Unicode in the encoded Content-Disposition parameter. A range starting at the final byte and ending beyond the attachment returned exactly one byte and reported the clipped end offset. Range requests for deflated grain members, including streamed ZIP members with data descriptors, returned the requested uncompressed bytes and the uncompressed total size in Content-Range.

- The macOS read-only data-folder suite verified a wrapped grain archive with a Unicode ZIP comment and another with a 65,535-byte comment. The card opened and both attachment and avatar bytes matched with linked and CLI SQLite.

- Read-only grain attachment details show escaped UTF-8 previews for text and JSON members up to 64 KiB. The macOS HTTP suite verified the escaped text and original download bytes with linked and CLI SQLite. It also verified that a 65,536-byte ZIP member is previewed, a 65,537-byte member is download-only, and both downloads are complete. A text member containing invalid UTF-8 also remained downloadable byte for byte without an inline preview. A JSON attachment rendered its markup characters as escaped text and kept the original download bytes. An empty text member showed a download link with a zero-length response and no inline preview. A byte-range request for that member returned HTTP 416 and reported a total size of zero.

- Read-only grain attachment detail pages now display inline previews for raster images stored in the archive. The macOS HTTP suite followed the Arabic detail page’s image URL and verified the original PNG bytes with linked and CLI SQLite. The suite verified inline PNG headers for previews and attachment headers for downloads of the same image. A partial preview kept its inline PNG headers and returned the requested image bytes. A missing raster member produced no image or download link on the detail page and returned HTTP 404 for direct download and preview.

- The macOS read-only data-folder suite verified a grain backup whose ZIP filename contains spaces, Unicode and a literal plus sign. The Arabic overview link preserved the filename and language through the archive redirect, and the generated board and card links preserved the filename and returned Arabic pages, the board index opened and the attachment matched the original bytes with linked and CLI SQLite.

- The macOS read-only data-folder suite followed an attachment link from an Arabic grain card and verified that the file detail page kept Arabic and right-aligned its metadata row headers. Its download link kept the selected language and grain and returned the requested bytes for both full and suffix-range downloads, and the breadcrumb returned to the same grain card in Arabic. Linked and CLI SQLite both passed.

- The macOS read-only data-folder suite verified a wrapped grain archive with ZIP64 end-of-central-directory records. The card opened and both attachment and avatar bytes matched with linked and CLI SQLite. ZIP64 central-directory member sizes and offsets still need verification.

- The macOS read-only data-folder suite verified a wrapped grain archive whose members use ZIP64 local headers. The card opened and both the attachment and avatar matched their original bytes with linked and CLI SQLite.

- The macOS read-only data-folder suite verified a streamed grain ZIP with deflated members and ZIP data descriptors. The card opened and both the attachment and avatar matched their original bytes with linked and CLI SQLite.

- The macOS read-only data-folder suite verified a wrapped grain ZIP with deflated members. The card opened and both the attachment and avatar matched their original bytes with linked and CLI SQLite.

- The macOS read-only data-folder suite verified a wrapped grain ZIP with explicit directory entries. The card opened and the attachment and avatar bytes matched the originals with linked and CLI SQLite.

- The macOS read-only data-folder suite verified recovery of a wrapped grain backup with a short rollback journal and a matching super-journal that contains Windows paths. Both linked and CLI SQLite recovered the committed board title using FerretDB-written fixtures.

- The read-only domain overview uses the same linked row header for readable and unavailable databases. The macOS HTTP suite verified right alignment for both cases in Arabic with linked and CLI SQLite.

- Read-only card attachment tables use the linked filename as the row header for file type, size and download. The macOS HTTP suite verified English and Arabic header alignment with linked and CLI SQLite.

- The read-only domain and board indexes use domain and board names as HTML4 row headers. The macOS HTTP suite verified the domain header and the English and Arabic grain board headers with linked and CLI SQLite.

- Read-only HTML4 board, minimap and attachment tables identify column headers with scope="col". The macOS data-folder suite checked board and attachment markup with linked and CLI SQLite using FerretDB-written fixtures. The archive minimap regression also checked list and swimlane header scope and preserved list order on both backends. It also verified left-aligned swimlane headings in English and right-aligned headings in Arabic.

- The macOS read-only data-folder suite verified that a grain backup with an empty WAL or rollback journal still displays the board from its SQLite database. The check passed with linked and CLI SQLite using FerretDB-written fixtures.

- The macOS read-only data-folder suite verified grain backups pairing wekan.db with the short wekan.wal or wekan.nal sidecar. Linked and CLI SQLite both showed the committed board title and left the source files unchanged. The suite used FerretDB-written fixtures.

- The macOS read-only data-folder suite verified that a grain backup nested under ZIP directories with spaces and Unicode opens its card and serves the original attachment and avatar bytes. The check passed with linked and CLI SQLite using FerretDB-written fixtures.

- The macOS read-only data-folder suite verified that a grain backup containing both a WAL and a rollback journal for the same database returns HTTP 404 in either ZIP entry order. The check passed with linked and CLI SQLite using FerretDB-written fixtures.

- The macOS read-only data-folder suite verified that a grain backup containing both the long and 8.3 rollback journal names for the same database returns HTTP 404. The check passed with linked and CLI SQLite using FerretDB-written fixtures.

- The macOS read-only data-folder suite verified that wrapped and nested grain backups recover the committed board title even when another directory contains conflicting rollback and super-journal files. The check passed with linked and CLI SQLite using FerretDB-written fixtures.

- Read-only WeKan detail tables mark swimlane and field labels as HTML4 row headers. The macOS data-folder suite verified row scope and Arabic and English alignment with linked and CLI SQLite. [Change](https://github.com/wekan/welite/commit/ee9ea19d4c565a9ef618e19d3403b6c27b7a0fb9).

- The read-only domain and board overviews mark their table column headers explicitly in HTML4. The macOS embedded HTTP suite verified the translated domain header in Arabic and Finnish with linked and CLI SQLite. [Change](https://github.com/wekan/welite/commit/ecaba3048e913c172b980570d0350e82c54288aa).

- The embedded HTTP suite passed on macOS with linked and CLI SQLite from directories containing only the server executable. It verified clean shutdown, admin and Designer bootstrap, translated sign-in, exact embedded asset bytes, and HTML4 board and attachment pages. Both embedded backends also rendered the read-only data-folder page in Arabic with right-to-left direction and the localized missing-database message. [Regression](https://github.com/wekan/welite/commit/acfda8cb977123b68182a8b8d0053efcc3758012). A follow-up check verified the Finnish left-to-right rendering and translated missing-database message in both builds. [Finnish regression](https://github.com/wekan/welite/commit/d6bb0c347aa8b0bf128b012eb148df0826efd093). Both builds also preserved Finnish and Arabic when following a domain link to its localized missing-database page. [Navigation regression](https://github.com/wekan/welite/commit/5b5f86349a159b386b96c2d9b5b2e3e4bb994998).

- The macOS shutdown suite passed with linked and CLI SQLite. SIGTERM and SIGINT exited cleanly with idle, busy and partial HTTP connections. The suite also verified immediate restart and database integrity.

- Shared macOS WebKit coverage verified that undo restores a null custom field, redo restores its multiline Unicode value, and restoring an earlier History row replaces a later REST edit. The regression passed on Weddy and WeLite.

- All 22 shared History field tests passed in macOS WebKit on Weddy and WeLite. The run included restoring the minicard list-title preference and checking that an invalid spent-time correction is rejected.

- The strict 8.3 shared-storage HTTP suite passed on macOS with linked and CLI SQLite. Running FerretDB discovered a database provisioned by WeLite, and an API login survived WeLite restart. The suite also verified cookie-free sign-in, short WAL and SHM names, and preservation of an existing native database. The test used matching short-name builds for FerretDB, WeLite and Python SQLite.

- Verified the read-only data-folder suite on macOS with live FerretDB v1 short-name WAL and SHM files and again after FerretDB shutdown. Both WeLite backends used SQLite 3.53.4 built with SQLITE_ENABLE_8_3_NAMES=2. The suite verified unchanged source files. [FerretDB build source](https://github.com/wekan/FerretDB/commit/2b232f17).

- Read-only grain backups can have nested wrapper directories. WeLite locates the database and attachments under the same prefix and refuses parent-directory path components. The macOS HTTP suite passed with linked and CLI SQLite using FerretDB-written fixtures. [Change](https://github.com/wekan/welite/commit/6b7f35d7ac01b11829f18e0e477d59429a95d8ab). The same suite verified that nested WAL backups show the committed WAL data, and that nested rollback backups with a matching super-journal discard uncommitted changes. [Recovery tests](https://github.com/wekan/welite/commit/e7c4761b799029bae9fabe64ea27436a26f416b9). A backup with two databases in separate nested grain directories returns HTTP 404. [Ambiguity regression](https://github.com/wekan/welite/commit/368e37c1133cd46d90bae88e8223e7fb91a0cb7b). The macOS HTTP suite also verified that avatar downloads use the nested database prefix and return the original image bytes with linked and CLI SQLite. [Avatar regression](https://github.com/wekan/welite/commit/0af5dde1e3681842fa7e4bb922ab3a6ebe00a555). A repeat run used databases generated by a local FerretDB v1 build and passed with linked and CLI SQLite both while FerretDB was running and after shutdown. The suite verified that the source files stayed unchanged. [FerretDB source](https://github.com/wekan/FerretDB/commit/f063b6cd811396a1c10b6076d326bd9c962684a3).

- Verified on macOS with linked and CLI SQLite that read-only grain recovery returns HTTP 404 when a rollback journal references a missing or unrelated super-journal. A matching super-journal recovers the committed board title without changing the source files. The HTTP suite used checked-in FerretDB-written fixtures.

- The macOS WebKit History run exercised 63 WeLite cases covering attachments, archive state, checklists, comments, dependencies, list WIP, swimlane positions and voting. All succeeded. Undo now uses reverse insertion order when timestamps tie, so copied items are undone before their checklist. The checklist-copy case passed 10 consecutive times without retries in macOS WebKit with shared SQLite. [Fix](https://github.com/wekan/welite/commit/fd643d6de7580ad76e222e7b3f34b5b88aedcaad). The full macOS Admin HTTP suite passed with both native linked SQLite and the SQLite CLI backend using a fixture that forces the item and checklist timestamps to tie. [Native regression](https://github.com/wekan/welite/commit/c8720f0f5bc00cbc750890809efa239f7fbb7954).

- Weddy preserves the final consuming capture in greedy, open-ended nullable String Template repeats followed by a delimiter. All 35 shared nullable-capture cases passed in macOS WebKit on Weddy and WeLite. [Go fix](https://github.com/wekan/caddy-wekan-plugin/commit/e27a9c6ab26265be0a9105a2f0dd17513a249af9).

- A lazy String Template range with 1,200 required nullable iterations renders an empty nested capture when the final required iteration leaves it unmatched. The shared regression passed on minicards and card details in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/76ac837bc32e79c5835cc7852ac14626181d45cc).

- String Template fields render the final named capture on minicards and card details when a nullable group repeats nested variable-width alternatives. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/c97ea694c373dfaf9ad5b22de9493416404a7ff0).

- Card History search finds a previous title despite different casing and surrounding spaces, and treats a plus sign literally. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/7070f6808c16c9df5eb552ca3750d41b350abf97). Applying the lifecycle filter also retains the search term and returns only rows matching both controls. [Combined filter test](https://github.com/wekan/weddy/commit/b39ce09ee3d1bcfa8e09b869f39fe9c0c7ee101c).

- The Card History lifecycle filter retains deletion and restoration rows and hides unrelated title edits. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/0a99ad43a5e2527372a74a6b23d3ad285bea0be1).

- The full WeLite Admin HTTP suite passed on macOS with linked SQLite. Updated the Jira fixtures to verify issue keys in card titles and to reimport the complete dependency export, preserving the directions of the links. [Regression](https://github.com/wekan/welite/commit/614086294f7d6fe2ad4a5436497f0c9c6c8163f5).

- Restored macOS HTTP coverage for reconstructing Jira sprint snapshots from issue history, exporting the reconstructed estimates to Excel, and falling back to an eligible release in OpenProject, GitLab and Linear. The Jira and OpenProject transfer regression passed in full. [Regression](https://github.com/wekan/welite/commit/84267821bc3fde6e60f433fb82f43ce8eee3d280).

- Read-only WeKan data pages align board, card, attachment and archive table headers to the viewer's reading direction using HTML4 attributes. The macOS HTTP suite verified Arabic and English on read-only grain board and card pages with linked and CLI SQLite. [Change](https://github.com/wekan/welite/commit/1d995b39033a269559077456d74d10b1c8280045).

- The shared retrospective creation test verifies that exactly one board creation activity is attributed to the creator on the new board. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/f6c7bb05a6f9d6e36763db5b760cfcae41da2faa).

- The shared retrospective creation test verifies the redirect, private board, creator membership, default swimlane and four ordered meeting lists. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/df42a2fdb7cce52a90b2467ffca0d48e34f7629a).

- Retrospective creation returns 403 when disabled at the site or board level and 404 for archived boards. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/af9a566f5e7a84d3acc4a19de859ca8b305e23a9).

- The shared Scrum meeting test verifies that either a site or a board switch can disable its helper, including when the two switches disagree. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/dd79ba6b7911feb1811955c8b4ee0298c30c6fca).

- The shared Scrum meeting test verifies independent standup and retrospective settings at both the site and board levels. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/49d38e73d6f7db0be259020a443f4727dedb3226).

- The shared board Scrum settings test verifies that disabling standup and retrospective helpers is reflected in the meeting availability endpoint. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/ce9986d4cdde95ada61ffa2580d53935c2ca11e9).

- The meeting availability endpoint returns 404 for archived boards, including requests from board members. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/6e5fd8d8a33f093c0e601f741ef578e7a96aa007).

- The shared Admin Panel test verifies that site-wide standup and retrospective switches reach board members through the uncached meeting availability endpoint. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/b1016f18b07e8cfd5611b03ebe49347c69879c48).

- The shared Card History test verifies that restoring Show List on Minicard updates the visible badge and records the source History entry. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/a1e4852b5cd050115e1700e07326becfdfdbd003).

- The shared Card History test verifies native undo and redo for Show List on Minicard. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/3c468136f85e07cc00559fc6eba19359f3d6576c).

- Card History records changes to Show List on Minicard, displays the previous and current values, and restores a selected value. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/be83302028902619be9fa04fcb430b1efa3c7e26).

## Asana import

- The shared Asana importBoard regression verifies that selecting Scrum creates a release and links the milestone card, while excluding Scrum keeps the card without a release. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/2e0f7224302c795556501956f0ad2cf25510128c).

- The shared Asana regression verifies that Subtasks exports parent links and Checklists exports embedded checklist items. Both field selections passed independently in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/afd38a020b6867180cba51779e9f56128d148653).

- Asana exports retain explicit task completion when Dates is deselected and omit the completion timestamp. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/955b2672233e71a982d732f9c6d9e7e52c0304e9).

- The shared Asana round-trip verifies that the task permalink survives alongside the notes in the card description. It passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/a524c8b53b13166dc8b64232a738f56e93f7506c).

- The shared Asana regression verifies that a board with no cards retains its release, planned end date and source ID across repeated transfers. It passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/65f7a274059f44b1982b48b3c0bd796ad498b482).

- Asana reimport restores release assignments and ignores card parent and blocker links that point to milestones exported solely to represent Scrum releases. All three shared Asana cases passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/d435825bcd11b406ba9cc9aa8d634ed8a27fb57a).

- Asana round trips preserve the order of secondary releases assigned to a card. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/dbe21da1f0a9f86e9edf48f75a181d4e3695cedc).

- The primary release of a card with multiple release assignments survives an Asana export and reimport. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/b0832dfe81ef543139197332185e550f81fa9b02).

- Asana imports and exports preserve multiple release assignments per card. All three shared Asana tests passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/7e33a7e069ce4d03ee951631077b3fb98c45e925).

- Full-board Asana exports with Scrum selected preserve cancelled releases and restore their state on reimport. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/b6178d31dd6fca82ebd2e757476586d15a7eb341).

- Milestones generated for Scrum releases restore releases and assignments without adding milestone cards on reimport. All three shared Asana tests passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/ed6afe20a7cbccf1d4c184066f3727b9f237c319).

- Asana milestone exports reuse the original milestone ID when available and unique in the export. The shared regression verified original ID retention after reimport in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/ac5f45e02735a00afbf2476a5dcec64d0e71fc0b).

- Full-board Asana exports with Scrum selected include unassigned releases. Scoped exports include only milestones linked to the exported cards. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/85d89d093dfddbe5336a6475ee99d1a6a4aafbe4).

- With Scrum selected, Asana exports include assigned releases as milestones, with release dates and dependencies that restore card assignments on reimport. All three shared Asana tests passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/2771e5c450e948a3522f7d67ddf3b4ecf961e706).

- Asana exports carry the board title as the project name, and imports use the project name as the board title. The shared round-trip passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/30ecb9fb1b02fa2b9025d6ae0106aca5b12284af).

- Asana imports accept recorded minutes supplied as numbers or numeric strings. The shared round-trip verified that 75 minutes imports as 1.25 hours and exports as 75 minutes in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/fd7d8157c82d499ac946de894337d79812de3670).

- Asana exports include section IDs so cards in distinct sections with the same title remain in separate lists after reimport. All three shared Asana tests passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/10642549d83d7a8042e0d075d14f8e16c31c4097).

- Asana transfer preserves explicit completion and completion dates independently of section titles when Dates is selected. All three shared Asana cases passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/240c60be0776a204973801cf3853acfd11e9fb2c).

- The shared Asana round-trip verifies text and numeric custom fields, including zero, when exported field entries contain names without Asana IDs. It passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/2c6cb3faaefcad3b29b999c8a1e9d771680034cf).

- The shared Asana round-trip verifies that parent links, blockers and completed checklist subtasks survive export and reimport. It passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/31032ec74fc7039ba6a9584ad8c50ad1747482d6).

- Asana imports preserve blockers listed under either dependencies or dependents and store a single link when both describe the same pair. All three shared Asana import tests passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/87198f6f5bb9bbcef683c594de652ff44594de31).

- Asana imports preserve parent links and blockers. Subtasks already imported as cards are skipped in checklists, while checklist-only subtasks retain their completion state. All three shared Asana import tests passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/30b54bcd495a201e917f3a788a3c484e68d4a9f3).

- The Asana import form can omit Scrum planning while keeping milestones and their blockers as cards. Both Asana import cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/e79cc4a98df3959259c1633094d629269be9649c).

- The Asana import report now explains missing blockers, overlapping milestone assignments and omitted milestone dates. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/45dc3cf841317bd91d387d2b2c334039923252a5).

- Asana milestones import as Scrum releases with planned and completion dates, original milestone IDs, and card assignments from dependencies and dependents. The shared regression passed in macOS WebKit on WeLite and Weddy. [Shared test](https://github.com/wekan/weddy/commit/b924b9e8d6065e670f3339991257b05dc2c5b8da).

## Git issue import

- Generated GitLab planning IIDs stay within the safe integer range when an imported IID reserves the maximum value. Both shared planning regressions passed in macOS WebKit on Weddy and WeLite. [Boundary test](https://github.com/wekan/weddy/commit/f0e441f8a668ba133956f3048aa5ad23dbbe65f1).

- GitLab exports build iteration and milestone mappings once per board and reuse them for each issue. All six shared Git issue import and export cases passed in macOS WebKit on WeLite. [Change](https://github.com/wekan/welite/commit/30a4c1e4f0f5f6c6f15c688a8a9a7a90d63a2186).

- GitLab export reserves imported iteration and milestone IIDs before assigning generated IIDs to local records. The shared collision regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/41f06ef38d6a60bfb98ec97047616aeda9b207af). Reimport and re-export preserved original and generated IDs, IIDs and issue assignments. [Round-trip test](https://github.com/wekan/weddy/commit/fe9402356b22f3df14bd1e32faa7664c14f1841a).

- GitLab iteration and milestone transfers retain the original IID alongside the global ID when the two differ. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/707e8c806d0c7e284e655767661543383aecb9c3).

- GitLab exports retain original numeric iteration and milestone IDs when Scrum is selected. Issues sharing an assignment export the same planning ID. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/bb0371cb0f6d646bb098eda87f86581802757c2d). The shared test also verifies that locally created sprints and releases receive IDs that do not collide with imported ones. [Mixed planning test](https://github.com/wekan/weddy/commit/bd863f3c13289605feec35415510153839e95f09).

- GitLab task completion round-trips through the Tasks custom field, including zero completed tasks. Exports omit it when custom fields are deselected or the issue has no task counts. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/4d8ec48c356c52eba299af8a97af7deca772f00c).

- GitLab issue weight round-trips through the numeric Weight custom field, including zero. Exports omit it when custom fields are deselected or the issue has no weight. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/376a860fbe5234d79a7d2e849c51760a584ebb9a).

- WeLite imports GitLab recorded spent time in hours alongside the estimate and exports both back in seconds when selected. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/7329c516267640e428b4365934f3cba0504d77ba).

- WeLite imports GitLab, GitHub, Gitea and Forgejo issue estimates as numeric hours and exports them back in seconds. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/ddbc648bdef58986b5d9934fb2f1df5054d218a0).

## GitHub-compatible exports

- GitHub, Gitea and Forgejo exports convert selected legacy decimal-string time estimates from hours to seconds. WeLite now matches Weddy for these stored values. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/58439d7e9ba1eb378e2df4b8dad966beb93e4d7f).

## GitLab export

- WeLite GitLab exports map the selected Time estimate (hours) custom field to time_estimate in seconds, alongside total_time_spent when Dates is selected. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/e9c649758e597844d2809ab7b6b833d0d43dcc12).

## Zenkit export

- Zenkit exports preserve selected typed custom fields, including numeric zero, unchecked checkboxes and dropdown labels, and omit them when deselected. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/c984ea2577a4bc7c692bb4aabd52375588dc1979).

## List Sync copy and import

- The shared tests verify that repeated REST and board-method copies give each copied list a distinct List Sync credential identity. Both cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/7e65d742ebb1957fafb9ae29d79c5496c06a9d0f).

- The shared board-copy tests verify that REST and board-method copies leave List Sync credential records linked to the original list. Both cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/3cdc5d8548d24eb8f268501f3efb5da4ffa47cb9).

- The shared cross-board REST list-copy test verifies that reusing a matching destination preserves both existing cards’ List Sync bindings while the new card has its own local state. The test passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/f8396804cdb4a2918a35d73e0f4816dfe49d95d4).

- The shared board-copy tests verify that REST and board-method copies leave List Sync credential generation, the credential fence and write-back errors on the original list. Both cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/00e7d8f3c82977e40f776c7198de89d1a046d6e3).

- Scoped imports with cards and swimlanes but no lists create one fallback list per occupied swimlane. Cards keep their swimlane and each fallback list gets a distinct List Sync identity. All ten shared scoped export and import cases passed in macOS WebKit on both apps, including the single- and multi-swimlane fallback cases. [Shared tests](https://github.com/wekan/weddy/commit/c39fad016d8ba840bf76c2323f4a060cf22e0bf1).

- Scoped swimlane imports from JSON and ZIP now create lists in the imported swimlane on both apps. The new lists get fresh List Sync identities and the original lists retain their settings. All eight shared scoped export and import tests passed in macOS WebKit on both apps. [Shared tests](https://github.com/wekan/weddy/commit/b6b686678d65dbe9a86a9cd092624ca01d9ef74a).

- Scoped list imports from JSON and ZIP give the new list a fresh List Sync identity and leave the source settings and status mapping on the original list. Both cases passed in macOS WebKit on Weddy and WeLite. [Shared tests](https://github.com/wekan/weddy/commit/4c99f3e568f6c8557e5f2ca19bf8acdb35fabd26).

- Weddy and WeLite create a fallback list with a fresh List Sync identity when a board import supplies cards without any lists. All 11 shared List Sync copy and import tests passed in macOS WebKit on both apps. [Shared tests](https://github.com/wekan/weddy/commit/3a1f4a7dc265613ed12f5dc48824ea887013b951).

- WeLite shared-storage imports assign a fresh List Sync identity to the fallback list created for cards without a supplied list. macOS WebKit verified that two imports create distinct identities and place each card in its generated list. [Browser test](https://github.com/wekan/weddy/commit/9b047000ea26e5eb457264f9d2701df3a39fbdce). [Change](https://github.com/wekan/welite/commit/2be61dfba0a10294d06145c9839a9c705f6668f9).

- Full board copies through REST and the board copy method give copied lists fresh List Sync identities and leave source settings, status mappings and card bindings on the original board. Both shared regressions passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/f6d8283d4353d2db2c1b7f76324ae36da5c4ac12). [Method test](https://github.com/wekan/weddy/commit/923a2c218ad0803aadb47a38f04205c2a04dfa51).

- Cross-board swimlane copies leave List Sync status mappings on the original lists. Shared macOS WebKit tests passed for both REST and method copies on Weddy and WeLite. [Shared tests](https://github.com/wekan/weddy/commit/da1790e70146500b656eba47cca2877ac69e7b06).

- A cross-board REST list copy that reuses a matching destination list preserves that list's own List Sync status mapping. Shared macOS WebKit coverage passed in both apps. [Shared test](https://github.com/wekan/weddy/commit/bfc48dc65583f359bfc508a3e3a835d1ea84863a).

- Board imports and standalone and REST list copies leave the source's List Sync status mapping behind. All three shared regressions passed in macOS WebKit on Weddy and WeLite. [Shared tests](https://github.com/wekan/weddy/commit/b1c35771b85d39108eacc7c4a1bee7edec9788fb).

- WeLite shared-storage imports assign a fresh List Sync credential identity to each new list, including imports without Scrum data. The shared macOS WebKit regression verifies that importing the same board twice creates distinct, nonempty identities and leaves both lists detached. [Shared test](https://github.com/wekan/weddy/commit/ba3b7724d984522df54c2200864fc62c4db03683).

- All eight shared List Sync copy and import tests passed in macOS WebKit on both apps. Coverage includes card, list and swimlane copies, invalid REST copy options, reuse of matching lists and source detachment on board import. [Shared tests](https://github.com/wekan/weddy/commit/198909d815c1b628935c07de4cc193f3d1db2315).

## String Template regex

- Lazy String Template ranges with a greedy optional literal-alternative body can cap long required counts by subject width while preserving the final empty iteration. All 17 shared wide-repeat regressions passed in macOS WebKit on both apps, including the case with 1,200 required iterations. [Shared test](https://github.com/wekan/weddy/commit/70102d7e74282f32ded44bf1bd769ff653ba7f5a).

- Wide nullable String Template ranges clear earlier nested captures when the last required iteration matches empty. The shared regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/95ef0b7a2789eed98b8f11a32b1d852f0b798000).

- Portable String Template regex supports open-ended nested repeats of nullable literal branches within the existing work budget. Optional iterations must consume text, so subject length bounds their number. The Pascal suite passed with PCRE2 loading disabled and the shared browser case passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/4e0edfb1471658c52ff4f303ff10964035d22ba4).

- Portable String Template regex supports finite nested repeat ranges with nullable literal branches. Required iterations may match empty and optional iterations must consume text. The Pascal suite passed with PCRE2 loading disabled, and the shared case passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/145ea47df18f4d5920ca36bf30c9af320f25d9f4).

- Portable String Template regex supports fixed nested repeats with literal branches that can match empty. The Pascal suite passed with PCRE2 loading disabled, and the shared case passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/c656a96b594e15291dcb0bbbc84ce336dae5f791).

- Wide nullable String Template repeats can use the number of viable start positions to limit expansion when the shortest branch gives an overly broad bound. The shared short-suffix regression passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/e7f2593b9dd8ce551f907c6c81249ef4d66f949f).

- Portable String Template regex accepts zero-minimum and open-ended quantifiers on nested noncapturing alternatives whose branches consume text, within the existing work budget. The Pascal suite passed with PCRE2 loading disabled and the shared open-ended case passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/6c1b61b90034501868351ec9001bb100c98e3294).

- Shared macOS WebKit coverage verifies wide nested String Template repeats on minicards and card details in Weddy and WeLite. Weddy expands small noncapturing group counts when RE2 rejects their combination with long inner runs. [Shared test](https://github.com/wekan/weddy/commit/290369b954c1282075f6fddf9f3cb1cdc9f479c4).

- Portable String Template regex supports positive bounded quantifiers on nested noncapturing alternatives in literal sequences. The Pascal suite passed with PCRE2 loading disabled, and a shared macOS WebKit test passed on both apps. [Shared test](https://github.com/wekan/weddy/commit/d6da139eac102ae2d3018c2e8a1417568b501a80).

- Portable String Template regex supports nested noncapturing alternatives inside literal sequences in nullable repeats. The Pascal suite passed with PCRE2 loading disabled, and all nine shared wide-repeat cases passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/642dd5efa78dbde77d44caf93c044941bb56e6e4).

- The portable String Template matcher supports alternatives made of sequences of literal runs in nullable repeats, including greedy and lazy run lengths. The Pascal suite passed with PCRE2 loading disabled, and all eight shared wide-repeat cases passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/2c5d01e638d8761810e84164bbc79eac2957e5e7).

- The portable String Template matcher supports variable-width single-literal runs as alternatives in nullable repeats. It honors branch order and greedy or lazy run lengths. The Pascal suite passed with PCRE2 loading disabled, and all seven shared wide-repeat cases passed in macOS WebKit on both apps. [Shared test](https://github.com/wekan/weddy/commit/60e3728663f1a3faa802aa102ab0a37f9c17dd0d).

- Wide nullable String Template repeats clear nested captures omitted by the final consuming iteration. Shared macOS WebKit coverage verified bounded and open-ended cases on minicards and card details in both apps. [Shared test](https://github.com/wekan/weddy/commit/7ea929c43198fad9881535272ce531a688718199). [Open-ended test](https://github.com/wekan/weddy/commit/ac3c855c0c95f07965d82282e1f188afb51229d0).

- Open-ended nullable String Template repeats also preserve the final capture across fixed literal branches of different widths. The portable Pascal suite passed with PCRE2 loading disabled, and macOS WebKit verified the result on minicards and card details in both apps. [Shared test](https://github.com/wekan/weddy/commit/da978723a25c4788837dbbc1c93f359badc8e617).

- Wide nullable String Template repeats now preserve the last capture across fixed literal alternatives of different widths in WeLite's portable matcher. The full portable regression suite passed with PCRE2 loading disabled. Shared macOS WebKit coverage passed on minicards and card details in both apps. [Matcher](https://github.com/wekan/welite/commit/cdbebacc9b1a80e86e3b06b5a1d1f0e287cbbbb8). [Shared test](https://github.com/wekan/weddy/commit/ab005be425f3321f83729a17831c7aa91dc41a6d).

## Card copy dialog

- The shared [card copy dialog test](https://github.com/wekan/wekan/blob/1e44a1ffc174b4e7070c4421e4a67e0cd45f9f3f/tests/playwright/specs/card-copy-boundary.e2e.js#L59) passed in macOS WebKit on both apps. The dialog creates one card with the new title and preserves the source title.

## History field coverage

- The shared History test verifies that selecting a REST label deletion in the History table restores the board label, its card assignment, and its original position. It also checks the author and source shown in the table and verifies the restore audit row. The test passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/4e06e665db2f6c90793315fb7d0735df8a6bb5e5).

- All 21 [shared History field tests](https://github.com/wekan/weddy/commit/ca4c879041769669c5205c6def1f50da6f9ed68b) passed in macOS WebKit on Weddy and WeLite. Coverage includes restoring card text, dates, people and labels, swimlane colors, completion and overtime flags, and exact spent time. The suite also verifies list and swimlane deletion summaries and the back arrow in both text directions.

## PDF search indexing

- Verified the macOS PDFKit fallback through HTTP with both command-line extractors absent from the server’s PATH. Upload, search, download and deletion passed with linked and CLI SQLite.

- The PDF-only HTTP suite uses installed extractors by default and offers an explicit controlled form-feed case. Both modes passed on macOS with linked and CLI SQLite.

- PDF search treats extracted form feeds as word separators so words on adjacent pages remain searchable. Verified over HTTP on macOS with linked and CLI SQLite and a controlled extractor that emits a form-feed page break.

- The macOS PDF indexing test verifies that a PDF exceeding the 64 MiB input cap by one byte produces no indexed text.

- PDF indexing checks the first 1,024 bytes for a PDF header before starting an extractor. The macOS HTTP tests verify that a non-PDF upload with a PDF filename and MIME type remains downloadable byte for byte without producing indexed text on either SQLite backend. A document with a short preamble before the PDF header still reaches PDFKit and yields searchable text. The PDFKit-only HTTP test confirms this for a generic MIME upload on both SQLite backends.

- PDF indexing validates extractor output before accepting it. The macOS regression verifies that MuPDF supplies usable text when Poppler returns invalid UTF-8 or embedded NUL bytes.

- PDF indexing tries the next extractor when the current one returns only spaces, tabs or page separators. The macOS tests verify that MuPDF output is used when Poppler returns only whitespace and that PDFKit extracts the text when both command-line tools return only whitespace.

- The macOS HTTP test verifies that blank and image-only PDFs remain downloadable byte for byte without adding search results, with linked and CLI SQLite.

- The macOS HTTP test verifies that text from both PDF pages is searchable, including accented text and a phrase spanning the page break, after upload and disappears from search when the attachment is deleted, with linked and CLI SQLite.

- Verified PDF upload, text search, original downloads and deletion on macOS with linked and CLI SQLite. The test also checks PDF detection for generic MIME uploads and confirms that malformed PDFs stay out of search results.

- The macOS PDF indexing test verifies that when both command-line extractors time out and PDFKit finds no text, the search index receives no partial output and the temporary input is removed.

- The macOS PDF indexing test verifies that PDFKit still extracts the original text after both Poppler and MuPDF time out and their partial output is discarded.

- Reserve a share of the existing ten-second PDF extraction limit for each available fallback. A hung Poppler process no longer prevents MuPDF from trying. Verified on macOS with a controlled hanging extractor.

- The macOS PDFKit test verifies that accented text on either side of a blank page is joined with one newline and returned at the exact UTF-8 byte limit and rejected when the limit is one byte smaller.

- The macOS PDF indexing test verifies that a timed-out extractor discards partial text and removes its temporary input.

- On Unix, PDF indexing resolves optional extractors from absolute PATH entries. The macOS regression checks that explicit current-directory entries are skipped and that extraction still uses the configured tool.

- Verify that PDF text extraction falls back to MuPDF when Poppler exceeds the output byte limit. The macOS test uses controlled command-line extractors and also exercises the native PDFKit fallback.

## List Sync copy coverage

- Shared macOS WebKit coverage verifies that a cross-board REST list copy preserves the matching destination list’s sync configuration, credential cleanup state and previous write-back error. [Shared test](https://github.com/wekan/weddy/commit/198909d815c1b628935c07de4cc193f3d1db2315).

- Copied and imported lists discard the original list’s last List Sync write-back error. All eight shared macOS WebKit copy and import tests pass. [Shared tests](https://github.com/wekan/weddy/commit/7ea9e8a4e28552965fc7b6be6e179a1cf418bcbe).

- New lists created by copying or importing start without the original List Sync credential cleanup generation and fence. All eight shared macOS WebKit copy and import tests pass. [Shared tests](https://github.com/wekan/weddy/commit/0245ec0cf245284221ccd28924e61ef8dd243411).

- All eight shared macOS WebKit tests for List Sync copy and import passed, covering card, list, swimlane and board copies, reuse of a configured destination list, and repeated REST board import. [Shared spec revision](https://github.com/wekan/weddy/commit/9b42913).

- Shared macOS WebKit coverage verifies that two REST imports of the same board create distinct board, list and card IDs and that both imports discard the original List Sync bindings. [Shared test](https://github.com/wekan/weddy/commit/9b42913d745f1306470260d8edf3c21a6d6039bc).

- Shared macOS WebKit coverage verifies that REST board import preserves card content while discarding external issue bindings and synchronization state. [Shared test](https://github.com/wekan/weddy/commit/a9f48be3b31e8195d18eecd16ec73df631ca5781).

- Shared macOS WebKit coverage verifies that a REST board import creates a new list identity and discards incoming List Sync source configuration, revision and credential identity. [Shared test](https://github.com/wekan/weddy/commit/66aee79169e20e1d7c37d86b56b0c0cce9c615d2).

- Shared macOS WebKit coverage verifies that a full board copy leaves List Sync configuration and credentials on the original list. [Shared test](https://github.com/wekan/weddy/commit/d2812a284285ed9d82a181873def7a81d817de8f).

- Shared macOS WebKit tests verify that standalone and REST list copies retain the original list’s settings only on the source list. [Shared tests](https://github.com/wekan/weddy/commit/c7fd0a4efde864011348d2a3575569bd0a86df76).

- Remove the source configuration and credential revision when cloning lists. Shared macOS WebKit coverage verifies that cross-board swimlane copies through REST and the method leave the original List Sync settings intact and detach the copied lists. [Shared tests](https://github.com/wekan/weddy/commit/3cd9c4c65325544e76c78cc3195ca99665a099bd).

- Shared macOS WebKit coverage verifies that a cross-board REST list copy preserves the matching destination list’s credential record, revision and acting user. [Shared test](https://github.com/wekan/weddy/commit/a93a6a6b99b444d2b16a0d681345281858814764).

- Shared macOS WebKit coverage verifies that copying a list across boards into a matching destination preserves existing card content and sync bindings while leaving the new copy detached from source sync. [Shared test](https://github.com/wekan/weddy/commit/4a430531f7842a4cbc8154b1e0d88259db382a41).

## History validation

- REST bulk label requests update valid cards and list missing IDs in notFound. Shared macOS WebKit coverage verifies both outcomes in one request. [Shared test](https://github.com/wekan/weddy/commit/74fa8d1dfcdb3b6adbb9648539aea7d4709363b9). Requests containing only missing cards return HTTP 200 with an empty updated array and list every missing ID in request order. [All-missing test](https://github.com/wekan/weddy/commit/e03cf4938adc85be1b79894c2240bc728e16e690).

- Shared macOS WebKit coverage verifies that the REST bulk label response returns the saved labels in request order. [Shared test](https://github.com/wekan/weddy/commit/191482f9e30a975dcbea5ea756f1bc3830079ab6).

- Shared macOS WebKit coverage verifies that a bulk member request retains a member listed for both addition and removal on every selected card. [Shared test](https://github.com/wekan/weddy/commit/4cb2ece00bcd5cd0580845d659f9c31bcfa2d16d).

- Shared macOS WebKit coverage verifies that a bulk label request retains a label listed for both addition and removal, matching WeKan’s remove-then-add order. An unrelated label stays in place and the added label appears only once. [Merge assertions](https://github.com/wekan/weddy/commit/be78b9478ba1a072085aed70adfeeee700d052f0). [Shared test](https://github.com/wekan/weddy/commit/78dc708ad01b57ad35972b15cfa2e9885d307fbf).

- Shared macOS WebKit coverage verifies that REST bulk label additions and removals update every selected card without creating label activity or watcher notifications. [Shared test](https://github.com/wekan/weddy/commit/cfb222359c2263cd960fcbd498839db10c158f43).

- Shared macOS WebKit coverage verifies that toggling a missing card label returns HTTP 404 and creates neither label activity nor watcher notifications. Successful changes notify a user watching both the card and the board once per change. [Overlapping watcher test](https://github.com/wekan/weddy/commit/03861298fd4dfe6d2b9f18818c2d9c941783428e). [Notification assertion](https://github.com/wekan/weddy/commit/aa79078f287582dcec6e38bf932d0914cdccfe78). [Shared test](https://github.com/wekan/weddy/commit/da4326ff7c2275efdc827f7e530b554266cdb535).

- Shared macOS WebKit tests verify that repeating a requester or assigner addition or removal preserves the card’s people list and creates no duplicate History row. Both tests also exercise undo, redo and restoration. [Shared tests](https://github.com/wekan/weddy/commit/68543ddaa3cafd3ac63f2e73e6101fe8eceba79e).

- Shared macOS WebKit coverage verifies that History displays member names when card members are added or removed and that restoring either row updates the card membership and records the restoration. [Shared test](https://github.com/wekan/weddy/commit/ca4c879041769669c5205c6def1f50da6f9ed68b).

- Shared macOS WebKit coverage verifies that a negative spent-time correction leaves the card unchanged and creates no History row. A valid correction still appears in History and can be restored. [Shared test](https://github.com/wekan/weddy/commit/f13c379140f915725b20090e3e3c85663d2d6979).

WeKan-Lite — the FreePascal reimplementation of WeKan: one native binary, SQLite-only, no-JS /
no-cookie capable, runs where Meteor cannot (Amiga 68k/PPC, MorphOS, AROS, Haiku, BSD, …).
Distilled from the [`wami/`](https://github.com/wekan/wami) and [`omi/`](https://github.com/wekan/omi) prototypes against the portable contract in `docs/`.

## Minicard badges

- Shared macOS WebKit coverage verifies that deleting the last text note hides the minicard count badge and restoring a note brings it back after reload. [Shared test](https://github.com/wekan/weddy/commit/2fc550ad7898f04d0dfc65482bc39e4717d70574).

- Shared macOS WebKit coverage verifies that Enter activates the focused minicard completion control and that its accessible name reflects the action available in each state. [Shared test](https://github.com/wekan/weddy/commit/7de8262771023f91c7489e8a1bc2bbc8db1a2fcd).

- Shared macOS WebKit coverage verifies that restoring a selected completion entry in card History updates the saved completion value and the minicard control. [Shared test](https://github.com/wekan/weddy/commit/981fd788865ecae76e2dd426e316f7e593ebb94a).

- Shared macOS WebKit coverage verifies that History undo and redo restore the saved completion value and that the minicard control reflects it after reload. [Shared test](https://github.com/wekan/weddy/commit/905f468e191613094df5b02650d8aff33ddc5835).

- Shared macOS WebKit coverage verifies that marking a minicard complete or incomplete records the old and new completion values in card History. [Shared test](https://github.com/wekan/weddy/commit/09598758a52002de37a691a4ca10476ddba97b6d).

- Shared macOS WebKit coverage verifies that the minicard completion control is hidden by default and can mark the card complete or incomplete after it is enabled. Both changes persist after reloading. [Shared test](https://github.com/wekan/weddy/commit/bd07aa146e964e281379991d8b42f22896e1b6e8).

- Shared macOS WebKit coverage verifies that an attachment can serve as the minicard cover only on its own card, even when another card on the same board references it. [Shared test](https://github.com/wekan/weddy/commit/1d66f8096371ae5e3f8a04bb380b2ff435d68226).

- Shared macOS WebKit coverage verifies that a stale reference to a deleted attachment stays hidden on the minicard and in card details. [Shared test](https://github.com/wekan/weddy/commit/c740782e0357d00fac8fa6df2d8ba56f303b6a8b).

- Shared macOS WebKit coverage verifies that deleting a cover attachment removes it from the minicard and card details. [Shared test](https://github.com/wekan/weddy/commit/6d7bd6972d29fd67c8ff8d5ead04cd8171c2fa02).

- Shared macOS WebKit coverage verifies that turning off the minicard cover preserves the saved attachment and the cover in card details. [Shared test](https://github.com/wekan/weddy/commit/6a15c08d92f10b887da2600d36f22dd818735a22).

- Shared macOS WebKit coverage verifies that turning the minicard dependency badge off and back on preserves the dependency count and custom icon. [Shared test](https://github.com/wekan/weddy/commit/2113e570f63c3262a333f27e4534a9e5983b0761).

- Shared macOS WebKit coverage verifies that the minicard vote badge updates its totals and highlights the viewer’s vote when it changes from positive to negative. Disabling and re-enabling the badge preserves the saved vote. [Shared test](https://github.com/wekan/weddy/commit/2072d390f1f0671174b60c00490eaedfb4ca4358).

- Shared macOS WebKit coverage verifies that linked minicard forecasts use finished cards from the source board and disappear when the viewer loses access to that board. [Shared test](https://github.com/wekan/weddy/commit/2d5f6300521b06d4820194d9b79c9b5d4034c635).

- Shared macOS WebKit coverage verifies that completing a card hides its minicard forecast and reopening it restores the forecast when enough finished cards remain. [Shared test](https://github.com/wekan/weddy/commit/8f26690c02097293d071375ae4ee425b6562d024).

- Shared macOS WebKit coverage verifies that linked-board minicards show a folder icon pointing to the target board and hide the link when the setting is off or access is revoked. [Shared test](https://github.com/wekan/weddy/commit/bead6f19202fb2af5d1a3cafb1346fa88b3079a7).

- Restore the missing icons for linked cards and boards on minicards. Shared macOS WebKit coverage verifies the linked-card icon and source URL and confirms that the icon disappears when the setting is off or source access is revoked. [Shared test](https://github.com/wekan/weddy/commit/010a9466e81ed1568d899ff80b516d68c939e916).

- Shared macOS WebKit coverage verifies that turning off the Planning Poker minicard badge preserves the card details panel and the saved question and estimate. [Shared test](https://github.com/wekan/weddy/commit/34d3010626f8e93886859a021769c7b9210b66ef).

- Shared macOS WebKit coverage verifies that minicards show multiple locations in order, display angle brackets as text, and honor the location and recent activity settings independently. [Shared test](https://github.com/wekan/weddy/commit/717d15c404ca0ca668162c40dd791882ebeca247).

- Shared macOS WebKit coverage verifies that hiding completed checklist items preserves the minicard checklist count and completion styling. Turning off the count setting hides the badge. [Shared test](https://github.com/wekan/weddy/commit/d78714473d8694c340f736b89633403f02db3d56).

- Shared macOS WebKit coverage verifies that a subtask on another private board counts toward minicard progress only after the viewer gains access to that board. [Shared test](https://github.com/wekan/weddy/commit/5ac2cd4c322d8cde2207917baf3638b0631edc06).

- Shared macOS WebKit coverage verifies that linked minicards show attachment counts and names from readable source cards and hide both after source access is revoked. [Shared test](https://github.com/wekan/weddy/commit/6544f2b14acbfdfa90a78f405ed2036a2ccbfc81).

- Shared macOS WebKit coverage uploads two files, deletes one, and verifies that the minicard attachment count and names omit the deleted file and follow independent board settings. [Shared test](https://github.com/wekan/weddy/commit/82397d1084a688e1748d5926867c365481ca4cea).

- Minicard member and assignee badges show the profile avatar when available and use initials as the fallback. Shared macOS WebKit coverage checks both avatar URLs and alternative text.

- Minicard member badges use the profile display name and initials when available. Shared macOS WebKit coverage verifies that member and assignee badges use the board-wide settings on older boards and honor separate minicard overrides.

- Verify the minicard issue type badge in macOS WebKit. The shared test checks the User Story icon and color, the fallback for a custom type, and that turning off the badge preserves the saved issue type.

- Verify the minicard sorting number in macOS WebKit. The shared test checks that the badge is hidden by default, displays fractional sorting numbers when enabled, and disappears when board-wide sorting numbers are disabled while preserving the stored number.

- Fix the ellipsis at the end of truncated minicard comment previews. Shared macOS WebKit coverage checks that previews show the latest three comments from the card and board and can be enabled independently of the count.

- Verify the minicard text note count in macOS WebKit. The shared test checks that the count includes only live notes for that card and board and that turning off the board setting hides the badge.

- Verify the minicard creator badge in macOS WebKit. The shared test checks initials, avatar URL and alternative text, and confirms that disabling the badge preserves the card creator. A second shared test verifies that linked minicards show the source creator while the viewer can read the source card and hide it when access is revoked.

- Verify the minicard spent-time badge in macOS WebKit. The shared test checks duration formatting, overtime color, and hiding the badge for zero time or when the board setting is off. A second shared test verifies that linked minicards show the source card’s duration and overtime color while the viewer can read it. Shared macOS WebKit coverage also verifies Flowtime interruption and Pomodoro completion counts on minicards with active timers, and that both badges disappear when the timers are inactive. Turning off either display setting hides its badge while preserving the active session and count.

- Verify minicard stickers in macOS WebKit. The shared test checks sticker names, fallback names and highlight classes, then disables stickers through the saved board setting. A second shared test verifies that linked minicards show source stickers only while the viewer can read the source card.

## Board View menu

- Board View uses two columns on desktop and one on narrow screens. Shared macOS WebKit tests verify English and Arabic layouts and open Time from the narrow menu. List Actions uses the same responsive columns. The shared test opens Set Width after switching to a narrow viewport. Swimlane Actions also adapts to the viewport. The shared test saves a swimlane color after switching to the narrow menu. Card Actions also adapts to the viewport. The shared test verifies the address passed to Copy Link from the narrow menu. Board Settings also adapts to the viewport. The shared test opens Date Settings from the narrow menu. Member Settings also switches between two columns and one. The shared test opens Edit Profile from the narrow menu. Card label pickers with at least eight labels use two columns on desktop. The shared test selects a label and opens Create Label from the narrow picker. Card Members adds a full-width search field and displays eight or more members in two columns on desktop. The shared regression filters the list without resizing the menu and adds the matching member. It also verifies the single-column layout on narrow screens and that clearing a search with no matches restores the full member list. Card Members now displays a localized No results status when the filter finds no matches and clears the status when results return. Pressing Down Arrow in the search field focuses the first match so it can be selected with Enter. Opening the picker focuses search, and Escape returns focus to Add Members.

## List headers

- Long list titles wrap within the header while the collapse and menu controls stay on the same row. The shared macOS WebKit tests verify English and Arabic board layouts and confirm that the menu remains usable. The rename textarea also stays within the title column, and the same tests save a renamed list.

## Card links

- Verify that Copy Link uses the browser address. The shared macOS WebKit test opens the board through a second hostname and follows the copied URL back to the same card.

## Card move History

- History shows both swimlane names when a card moves between swimlanes. When the list changes too, the row pairs each swimlane with its list. Shared macOS WebKit tests verify both REST moves and the displayed move reason. Cross-board History rows show board, swimlane and list names on boards the viewer can read. A shared macOS WebKit test seeds a cross-board row and checks both access cases. Shared macOS WebKit tests verify that REST and HTML5 card moves between boards record one History row on the destination board with both positions, including the REST move reason. The shared tests also verify undo and redo of both moves, including the saved card order. They also verify restoring both moves from the History table and recording the restore. Replay requires write access to both boards. The shared regression revokes access to the original board, verifies that undo leaves the card and undo state intact, then restores access and retries. Undo also reports a conflict when the card order has changed since the move and preserves the newer order.

## New card title drafts

- New card composers preserve unfinished titles when closed or reloaded in the same tab, and saving clears only the submitted draft. Shared macOS WebKit tests verify list and account separation. Drafts also persist on the server by account, list, swimlane and composer position. Shared macOS WebKit tests restore and clear a draft from a fresh browser context. Both apps also open, edit and clear Meteor-compatible draft documents in shared FerretDB while preserving other accounts’ drafts.

## Removed checklist item History

- Rule-driven checklist removal saves the checklist and its items in History for restoration. The shared macOS WebKit rule button regression passed in both apps.

- Redo removes a restored checklist and its items when their saved details match. The shared macOS WebKit regression passed in both apps and verifies that redo preserves edited items.

- Undo restores a removed checklist and its items. The shared macOS WebKit regression passed in both apps. Undo preserves an item whose ID is already in use and succeeds after the conflict is cleared.

- History restores whole checklists with their saved items, deadlines, and minicard visibility. Shared macOS WebKit tests passed in both apps for restoring REST and collection method removals and retrying the restore.

- Removing a checklist records its details and items together in History. Shared macOS WebKit tests passed in both apps for REST and collection method removal.

- Redo removes the restored checklist item again when its recorded details still match. The shared macOS WebKit test passed in both apps, including a refusal that preserves an edited item.

- Undo restores the original checklist item after removal. The shared macOS WebKit test passed in both apps.

- History restores removed checklist items to their original checklist. The shared macOS WebKit test passed in both apps, including a retry that leaves one copy of the item.

- Removing a checklist item now records its title, order, completion, deadline and assignee in History. The shared macOS WebKit test passed in both apps through REST.

## Checklist item assignee History

- History can restore, undo and redo checklist item assignments for active board members and clear assignments. The regression also verifies that restoring an assignment to a former board member leaves the item unassigned. Undo also preserves a newer assignment made after the History entry. The shared macOS WebKit test passed in both apps.

- History records when a checklist item is assigned or cleared and shows the active board member’s username. The shared macOS WebKit test passed in both apps.

## Checklist deadline History

- History can restore, undo and redo checklist and item deadlines. The shared macOS WebKit test passed in both apps. Restoring a saved deadline brings the date back, and restoring a cleared deadline removes it again. The shared tests cover deadline edits through card details and REST in both apps. Setting the same date twice or clearing an already empty deadline creates no extra History rows. Undo and redo preserve a newer deadline if the record has changed since the History entry. A refused redo can be retried after the expected deadline returns.

- Setting or clearing a checklist or item deadline from card details records both values in History. The shared macOS WebKit test passed in both apps.

## Checklist minicard visibility

- Card details now let users toggle whether a checklist appears on the minicard. History records the change and can restore it. All eight shared checklist History tests passed in macOS WebKit in both apps, covering checklist and item titles, item completion, visibility and bulk edit summaries. The regression checks that checklist items appear after enabling the option, disappear after disabling it, and return after a History restore. Undo and redo also restore the expected minicard visibility.

## Vote question History

- Restore vote count selectors. All eight tests in WeKan’s voting and watchers spec passed on macOS WebKit in both apps. The full spec is listed in both manifests.

- Verify board date display preferences in voting History. The focused macOS WebKit test passed in both apps and verifies that the board’s date-only format applies to saved and cleared voting deadlines.

- Verify card ballot changes stay out of History. The focused macOS WebKit test passed in both apps and covers casting, switching and retracting a ballot through the card UI.

- Verify deadline labels in voting History. The focused macOS WebKit test passed in both apps and verifies that setting or clearing each deadline produces a distinct card vote or Planning Poker label without exposing voter IDs.

- Run the complete voting and Planning Poker History spec in WebKit. All 15 tests passed in each app on macOS after restricting the guest checkbox locators to the Planning Poker section.

- Verify public card vote privacy for non-members. The focused macOS WebKit test passed in both apps and verifies that the tally shows the count before the reader joins the board and shows the voter name after they join.

- Show voters on public card votes. Active board members can see who voted for or against. The focused macOS WebKit test passed in both apps and verifies that private votes hide names.

- Set an optional deadline during card vote setup. The focused macOS WebKit test passed in both apps and verifies the deadline is recorded in History.

- Edit card vote deadlines from the card. Admins can save or clear the deadline while preserving ballots. The focused macOS WebKit test passed in both apps.

- Delete card votes from the card. The focused macOS WebKit test passed in both apps and covers the warning, cancellation, and History undo after deletion.

- Edit existing card votes. Board admins can update the question, voter visibility and guest access while preserving current ballots. Both focused macOS WebKit tests passed in both apps.

- Set up card voting from the card. Board admins can enter a question and choose voter visibility and guest access. The focused macOS WebKit test passed in both apps.

- Verify ballot privacy during active Planning Poker. The focused macOS WebKit test passed in both apps and verifies that a board member can see voter names after the round ends.

- Explain permanent Planning Poker removal. The confirmation uses WeKan's translated deletion warning. The focused macOS WebKit test passed in both apps.

- Remove Planning Poker from the card. The focused macOS WebKit test passed in both apps and covers canceling, confirming, and replaying the recorded removal.

- Verify guest access preserves the Planning Poker deadline. The focused macOS WebKit test passed in both apps.

- Edit Planning Poker guest access from the card. The focused macOS WebKit test passed in both apps and verifies that changing guest access preserves the estimate and ballots.

- Verify saving updated Planning Poker deadlines. The focused macOS WebKit test passed in both apps and checks that the revised deadline persists and is recorded when cleared.

- Edit Planning Poker deadlines from the card. Admins can view, update or clear an existing deadline. The focused macOS WebKit test passed in both apps and covers clearing a saved deadline.

- Set a deadline during Planning Poker setup. The focused macOS WebKit test passed in both apps and verifies the deadline is recorded in History.

- Choose guest access when enabling Planning Poker. Board admins can allow signed-in non-members on boards those users can read. The focused macOS WebKit test passed in both apps.

- Enable Planning Poker from the card. Board admins can open a round on a card where Planning Poker is inactive. The focused macOS WebKit test passed in both apps.

- Clear Planning Poker estimates from the card. The focused macOS WebKit test passed in both apps and verifies the History entry and preserved round deadline.

- Show the estimate on finished Planning Poker rounds. Both focused macOS WebKit tests passed in both apps, including fractional estimates and a zero estimate visible to a public board reader.

- Verify Planning Poker voter privacy for non-members. The focused macOS WebKit test passed in both apps and verifies that non-members can see counts without seeing voter names.

- Show voters on finished Planning Poker rounds. Active board members can see voter names after the round ends. The focused macOS WebKit test passed in both apps.

- Verify empty Planning Poker results. The focused macOS WebKit test passed in both apps and verifies that finishing a round without ballots shows zero counts and no winner.

- Highlight the winning Planning Poker choice. The focused macOS WebKit test passed in both apps and verifies the higher numeric choice wins a tie.

- Show counts for finished Planning Poker rounds. The focused macOS WebKit test passed in both apps and verifies that Replay hides the tally until the round ends.

- Expose the Planning Poker estimate editor. Board admins can save an estimate from a finished round. The focused macOS WebKit test passed in both apps.

- Expose Planning Poker Finish on cards. Board admins can end an active round from the card. The focused macOS WebKit test passed in both apps.

- Expose Planning Poker Replay on cards. Board admins can restart a finished round from the card. The focused macOS WebKit test passed in both apps.

- Verify Planning Poker replay without a deadline. Replay clears ballots and preserves the estimate without adding a deadline History row. The focused macOS WebKit test passed in both apps.

- Support starting a fresh Planning Poker round. `cards.replayPoker` clears ballots and the deadline, preserves the estimate and voting settings, and records the deadline change. The focused macOS WebKit test passed in both apps.

- Verify repeated voting deadline saves avoid duplicate History. The focused macOS WebKit test passed in both apps.

- Record previously stored voting deadlines when setting or clearing them. The focused macOS WebKit test passed in both apps.

- Compare saved voting deadlines by timestamp during undo and redo. The focused macOS WebKit test passed in both apps.

- Restore voting deadlines over stored EJSON or numeric date values. The focused macOS WebKit test passed in both apps.

- Verify voting deadline History conflicts and explicit Restore. The focused macOS WebKit test passed in both apps.

- Undo, redo and restore card voting deadlines. Replay updates the deadline and preserves ballots. All nine shared macOS WebKit voting tests passed in both apps.

- Record card voting deadlines in History. Saving or clearing a vote or Planning Poker deadline records the previous and new values. All nine shared macOS WebKit voting tests passed in both apps.

- Support setting card voting deadlines. The `cards.setVoteEnd` and `cards.setPokerEnd` methods accept ISO and EJSON dates and preserve ballots. All nine shared macOS WebKit voting tests passed in both apps.

- Support clearing card voting deadlines. The `cards.unsetVoteEnd` and `cards.unsetPokerEnd` methods preserve questions and ballots. All nine shared macOS WebKit voting tests passed in both apps.

- Verify Restore for cleared Planning Poker estimates. Restore clears a newer estimate, records the displaced value, and preserves current ballots. All eight shared macOS WebKit voting History tests passed in both apps.

- Verify zero estimate removal in Planning Poker History. Undo restores zero, and History displays the removal as `0 → —`. All eight shared macOS WebKit voting History tests passed in both apps.

- Record the estimate when removing Planning Poker with no saved question. Undo recovers the estimate without recovering deleted ballots. All eight shared macOS WebKit voting History tests passed in both apps.

- Support full Planning Poker removal. The `cards.unsetPoker` method removes the settings and ballots. History can replay the previous enabled state. All seven shared macOS WebKit voting History tests passed in both apps.

- Support full vote removal. The `cards.unsetVote` method removes the vote and its ballots. History can recover the question text. All six shared macOS WebKit voting History tests passed in both apps.

- Verify that changing guest voting alone creates no Planning Poker question History row. All five shared macOS WebKit voting History tests passed in both apps.

- Verify History replay when clearing vote questions. Saving an empty question hides voting, and undo restores the question with its ballots. All five shared macOS WebKit voting History tests passed in both apps.

- Verify History replay of the first saved vote question. Undo hides voting and redo brings it back while retaining ballots. All five shared macOS WebKit voting History tests passed in both apps.

- Save vote questions with History. The `cards.setVoteQuestion` method preserves ballots and records question edits. All four shared macOS WebKit voting History tests passed in both apps.

- Verify Planning Poker views after Restore. The shared macOS WebKit tests verify that restoring a saved enabled setting brings back the minicard badge and card section.

- Verify Planning Poker views after History replay. The shared macOS WebKit tests verify that undo hides the minicard badge and card section and redo brings both back.

- Show enabled Planning Poker on minicards. The shared macOS WebKit tests verify that enabling Planning Poker shows the localized badge and card section in both apps.

- Undo and redo first-time Planning Poker enablement. Undo removes the enabled setting when it was previously absent and preserves estimates and ballots. All four shared macOS WebKit voting History tests passed in both apps.

- Save Planning Poker settings with History. The `cards.setPokerQuestion` method preserves estimates and ballots. All four shared macOS WebKit voting History tests passed in both apps.

- Clear Planning Poker estimates with History replay. The `cards.unsetPokerEstimation` method preserves ballots and supports undo and redo. All four shared macOS WebKit voting History tests passed in both apps.

- Record Planning Poker estimate saves in History. The `cards.setPokerEstimation` method preserves existing ballots. All four shared macOS WebKit voting History tests passed in both apps.

- Replay Planning Poker questions from legacy snapshots. History uses the question when the saved estimate is unchanged. All four shared macOS WebKit voting History tests passed in both apps.

- History displays and replays WeKan's boolean Planning Poker settings. All four shared macOS WebKit voting History tests passed in both apps.

- Undo, redo and restore saved Planning Poker questions. Replay preserves the current estimate and ballots. All four shared macOS WebKit voting History tests passed in both apps.

- History shows saved Planning Poker question changes when there is no numeric estimate and keeps voter lists hidden. All three shared macOS WebKit voting History tests passed in both apps.

- History uses the translated labels Voting question and Planning poker estimate for the saved values. All three shared macOS WebKit voting History tests passed in both apps.

- Restore saved vote questions and Planning Poker estimates over newer edits. History records the displaced value and preserves current ballots. All three shared macOS WebKit voting History tests passed in both apps.

- Planning Poker History tests verify that undo and redo preserve newer estimates and current ballots, and that replay can be retried after the expected estimate returns. All three shared macOS WebKit voting History tests passed in both apps.

- Undo, redo and restore Planning Poker estimates while preserving the question and current ballots. All three shared macOS WebKit voting History tests passed in both apps.

- Undo, redo and restore vote question edits while preserving current ballots. Both shared macOS WebKit voting History tests passed in both apps.

## Attachment upload History

- Shared macOS WebKit coverage verifies that ordinary members can read board background History while Restore requires a board admin.

- Shared macOS WebKit coverage verifies that restoring a board background whose image has been deleted preserves the replacement background in both apps.

- Board background changes show the previous and new filenames in History. Both focused macOS WebKit background and cover tests passed in both apps.

- Board admins can undo, redo, and restore background image changes from History. The shared macOS WebKit test passed in both apps.

- Setting or clearing the board background image now records the previous and new values in board History. Both focused macOS WebKit tests passed in both apps.

- Shared macOS WebKit coverage verifies that restoring a cover whose image has been deleted preserves the current replacement cover in both apps.

- Cover changes show the previous and new filenames in card History. The shared macOS WebKit test passed in both apps.

- Undo, redo and restore card covers from History. A saved cover must still be a live image on the card. The shared macOS WebKit cover regression passed in both apps.

- Setting or clearing a card cover records the previous and new cover in History. The shared macOS WebKit cover regression passed in both apps.

- Shared macOS WebKit coverage verifies that selected Restore reapplies a saved attachment filename, preserves the file bytes, and records the restore. Both attachment History tests passed in both apps.

- Shared macOS WebKit coverage verifies that attachment rename undo and redo keep the original file bytes downloadable under the restored filename. Both attachment History tests passed in both apps.

- Shared macOS WebKit coverage verifies that deletion redo preserves attachments renamed after undo and succeeds after the saved filename returns. Both attachment History tests passed in both apps.

- Undo brings back a deleted attachment with its original bytes, and redo hides it again. Both shared macOS WebKit attachment History tests passed in both apps.

- Restore an undone attachment upload from its History entry. Both shared macOS WebKit tests passed in both apps, including recovering the original bytes and retrying without creating a duplicate restore.

- Shared macOS WebKit coverage verifies that undo preserves an attachment renamed after upload and that its bytes remain downloadable. Both attachment History tests passed in both apps.

- Undo hides an uploaded attachment and redo restores the original file bytes. Both shared macOS WebKit attachment History tests passed in both apps.

- New attachment uploads record their filenames in History. Both shared macOS WebKit attachment History tests passed in both apps.

## Comment History

- Undo and redo comment creation from History. Undo preserves an edited comment and redo restores the original ID, author and text. All six shared macOS WebKit comment History tests passed in both apps.

- Card and rule comment creation records the original text and author in History. All six shared macOS WebKit comment History tests passed in both apps, including creation through REST and rules.

- Redo removes the restored comment again when its recorded content still matches. All five shared macOS WebKit comment History tests passed in both apps, including a refusal that preserves an edited comment.

- Undo brings back a removed comment with its original author and text. All five shared macOS WebKit comment History tests passed in both apps.

- History shows edits to and from empty comment text. All five shared macOS WebKit comment History tests passed in both apps.

## Bulk checklist History

- History shows the previous and current item states after a bulk checklist edit. The focused shared macOS WebKit test passed in both apps. The full checklist editor workflow also passed, covering preview, cancellation, stale confirmation, undo and redo, and rejection of a stale undo.

## History deletion timestamps

- History labels an added deletion timestamp as Removed and a cleared timestamp as Restored. The shared macOS WebKit tests passed for cards, lists and swimlanes in both apps. The tests verify both directions for cards, lists and swimlanes.

- History shows the previous and current deletion timestamp. The shared macOS WebKit tests passed in both apps for card deletion summaries and archive restoration. The shared list and swimlane deletion summary tests also passed in both apps.

## Shared WebKit tests

- The shared tray regression verifies that dismissing one notification leaves the other notification intact. It passed in WeLite and Weddy.

- The shared tray regression passed in WeLite and Weddy, verifying that clearing an existing notification’s read timestamp preserves the notification.

- Removed redundant manifest entries for the avatar subpath and History read-scope specs. All eight tests passed in macOS WebKit in WeLite and Weddy.

## Pivotal CSV export

- Pivotal CSV import lets users omit Scrum planning while keeping imported story estimates. The shared regression verified that clearing Scrum settings skips sprints, assignments and the estimate source while preserving the Story points value. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/5f38918299855540e5d7cf379e0e687cc02a2346). The importBoard method honors the same selection when importFields is supplied. [Shared method regression](https://github.com/wekan/weddy/commit/0acf8cc7ba300738e22a232ef7f9a50ed6f0fdae). [The shared Scrum-enabled test](https://github.com/wekan/weddy/commit/04d68885c6f97bdf9161f0a491ebfff2985f0f08) verifies that selecting Scrum for the same CSV imports the sprint and assigns the card, and uses the new Story points field for estimates. It passed in macOS WebKit on both apps. [The shared people mapping regression](https://github.com/wekan/weddy/commit/d3699d5b9fe124ff3f96c5885d7b1d002411d25a) verifies that mapping an external owner to an existing user preserves the Scrum exclusion. It passed in macOS WebKit on both apps.

- The shared Pivotal CSV regression verifies that excluding Scrum omits the Iteration column and excluding Description leaves the description blank. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/85c124ab57c5c8642dfcc9b12ec318135a9746ca).

- The shared Pivotal CSV test verifies that selecting Comments exports the comment text, mapped author and original date, and excluding Comments omits the column. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/0f7e9fa9fc9af265fbafcadbdf61da7d51d7f031).

- Pivotal CSV import assigns each label once per story, including when a label repeats the story type. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/b9a9cf54616c7c70ab5a7d5a2fef3a5418a6ca22).

- Pivotal CSV import orders lists by workflow state even when stories arrive in a different order. The shared regression verified Unscheduled before Unstarted in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/1c17f4e5edbdf1c8d1569017114e6a573cba88c3).

- Pivotal CSV import reports unsupported columns. The shared regression verified that an extra column appears in the report without creating a custom field. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/2f270adb861b8b30312c4809825ed7596bbdce18).

- Pivotal CSV import reports stories skipped because they lack a title. The shared regression verified that the other stories still import in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/9e41abcadd8fe6a0e878185f74cb0b6eca6e6784).

- Pivotal CSV import reports invalid story dates. The shared regression verified that an impossible deadline appears in the report and leaves the card due date unset in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/77a8196e3da8433ebd1d98bed518530004e97d94).

- Pivotal CSV import reports invalid estimates and priorities while accepting -1 and none as absent values. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/8d25c4fd9ea3b38991e151c0a1afa204d38cc35d).

- Pivotal CSV import uses the feature label for blank and unknown story types, reports unknown types, and recognizes known types regardless of case. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/cfa445610ac52726ea8b25ee1e90749fc28f2dd4).

- Pivotal CSV import places stories with a blank state in Unscheduled and stories with an unknown state in Unstarted. The import report identifies the unknown state. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/99de6417a6d6fec8971f8967cb619d5f93755ddc).

- Pivotal CSV import reports skipped Git branch and pull request references by story. The shared regression verified both warnings in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/7cd713e06d12ffa6fb15e0f30526068c76b2d43b).

- Pivotal CSV import preserves unresolved blockers that reference one imported story as card dependencies. The shared regression verified the new local card link and that a resolved blocker creates no dependency. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/96be9ded3049aa71c841fd1dba4ce2bda854ef27). [The shared import report regression](https://github.com/wekan/weddy/commit/fe40b44302dda96f91197eb5c0d0587bb98f5eff) also verifies warnings for resolved blockers and blockers that reference multiple stories. It passed in macOS WebKit on both apps. [The missing-target test](https://github.com/wekan/weddy/commit/2b65f8f4b1740104d25ce333e92ed06e2cac1e7f) verifies that both importers report a blocker whose target is absent from the CSV and leave it unlinked.

- Pivotal CSV import preserves checklist completion when Task and Task Status columns are grouped separately. The shared regression verified both completed and incomplete tasks in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/016435735c825a91b53707dad8c20e4720dda4c8). [The round-trip regression](https://github.com/wekan/weddy/commit/1c387d5a4b4cbfa961ddc5fc8b4206034367eeb3) verifies that selecting Checklists re-exports the items in order with their original completion status. It passed in macOS WebKit on both apps. [The field selection regression](https://github.com/wekan/weddy/commit/401773f250be75f92fdf935f3dbf344f6bcdc62d) verifies that both apps omit Task and Task Status columns when Checklists is excluded.

- Pivotal CSV import sets the board's Scrum estimate source to the imported Story points field and uses points as the unit. The shared regression verified the new field ID in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/a57d0f9f9eb9c8e875b7874f96a28314a80924b1). [A second shared test](https://github.com/wekan/weddy/commit/6c633f0b11f3465572b6b956a122d486168a82c2) verifies the same settings for a fractional estimate on a board without iterations, with Scrum left disabled. It passed in macOS WebKit on both apps.

- The shared Pivotal CSV round-trip test verifies that selecting Custom Fields exports a zero estimate and valid priority, and leaves the fields blank for the unestimated sentinel and an invalid priority. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/dd4d8296dab36cfd9e6c185a54811b463bd1b805). [The field selection regression](https://github.com/wekan/weddy/commit/ab806f619ffc289ba1a7eb01bd762e6d0f59c4f7) verifies that both fields remain blank when Custom Fields is excluded.

- Pivotal CSV import restores text starting with an equals sign from spreadsheet-safe exports. The shared regression verifies that a description keeps its original text on import and receives the protective apostrophe on re-export. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/a702ef2e2ca3752960bb25c2eb7abf02e588583f).

- The shared Pivotal CSV test verifies that the Make them all me option maps the imported story owner to the importing user and re-exports that username in Owned By. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/8b52c06636d43a63d7405edf8df501aabbd58d13). [The shared regression](https://github.com/wekan/weddy/commit/a2c37c846458e7e95f6dd9c9811e37e45c49116e) also verifies that two source owners mapped to the same user produce a single Owned By column on re-export.

- The shared Pivotal CSV test verifies that an external requester name survives import and re-export with the People fields selected. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/f6d56a9104adbb93e1dd0bce13a43bef00cb68d2). [The field selection regression](https://github.com/wekan/weddy/commit/9cf7086ce9b55b6458085b623adc25baae852bde) also verifies that excluding People leaves Requested By and Owned By blank.

- The shared Pivotal CSV round-trip test verifies that a release retains its deadline and an ordinary story exports with a blank Deadline field. The test passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/e3ca1705fa44b35ad40d014e5b76bdb1c90e90e9). [The field selection regression](https://github.com/wekan/weddy/commit/66111e123123e4c57e32e59babf073800263de39) verifies that both apps retain the release type and leave Deadline blank when Dates is excluded and Labels is selected.

- Pivotal CSV import preserves accepted stories as completed cards. The shared regression verifies that an iteration containing only accepted stories is skipped while its cards are still imported. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/6a2b74d289760c08d2f3142e5e38e14b2869f271). [The round-trip regression](https://github.com/wekan/weddy/commit/cd010b357252bb6d0d6116e46697ed64e441f41f) also verifies that both apps re-export the card as accepted with its original acceptance date and no iteration assignment.

- Pivotal CSV import preserves the full comment text when its apparent author and date suffix contains an invalid date. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/cf6576b991a411ba763ac1b02713b5d7a31f10f5).

- The shared Pivotal CSV test now covers numeric story creation, acceptance and deadline dates and the imported comment date. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/ead8835b3b96a18b5024065c4e508e5e4b6a9cd2).

- Pivotal CSV import now accepts M/D/YYYY dates in iteration, story and comment fields. The shared test verifies iteration dates split across stories. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/d8ea6f8331881c31df672fc5aa4fb33d77565f1f).

- Pivotal CSV import preserves planned start and end dates when different stories supply them for the same iteration. Both stories keep their sprint assignment. When dates supplied on different rows form a reversed range, import drops both dates and preserves both assignments. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/2fdbc723850c9680af5bc742bc07a0fe3295ee73).

- The shared Pivotal export test verifies that the largest safe iteration number is preserved while an out-of-range source number receives a generated value. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/8078d7ce5508f4b3101c6665ecd900d0e8635690).

- The shared Pivotal CSV regression verifies that two imported sprints claiming the same iteration number receive distinct numbers on export. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/06f228f92f4d606c81f8b27e256e43798abe6dd4).

- The shared Pivotal CSV test verifies that exporting one card preserves its full-board iteration number, even when a sprint outside the scope reserves a conflicting number. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/f11c5c9136182ada3a0d20757747694126557c50).

- The shared Pivotal regression verifies that an imported iteration keeps its number even when a local sprint sorts earlier and would otherwise take that number. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/c16478835f802d59d3b5d73e8b3b3addac947e58).

- Pivotal CSV exports preserve original iteration numbers when available and reserve them before numbering local sprints. The shared regression verified original number retention through reimport in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/51b1bd5551ae44342cc2270c4388055ef6101210).

- Pivotal CSV leaves both dates blank when an iteration ends before it starts and preserves the story assignment. Reimport restores the story in a planned iteration with both dates unset. The shared macOS WebKit test passed in both apps.

## OpenProject planning export

- OpenProject export uses the first eligible target version as the primary version when the original primary release is missing. The shared regression verified that both links point to the remaining version in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/6c72a1e81373d5fe1d840387a04f13296b679dca). [The shared cancelled-version regression](https://github.com/wekan/weddy/commit/028ab40311e9a52f3dd68b92228f2f5c3cb0b780) verifies that a cancelled primary release is excluded and both links point to the remaining version. It passed in macOS WebKit on both apps. [The shared ordering regression](https://github.com/wekan/weddy/commit/a78250f69f72fc0f17fcff3ca86971a79c5f9196) verifies that multiple eligible versions retain the card's assignment order when the primary version is missing. It passed in macOS WebKit on both apps. [The shared duplicate assignment regression](https://github.com/wekan/weddy/commit/b465c8fe5c0e600df05ce78b40421b42ffece3fc) verifies that each target version is exported once while preserving assignment order. It passed in macOS WebKit on both apps. A shared macOS WebKit test on both apps also verified that reimporting and exporting again preserves assignment order and the fallback primary version. [Round-trip test](https://github.com/wekan/weddy/commit/1cb2dfa7b254f7be2d25755a12a500ee86f7325d).

- OpenProject export preserves sprints and versions whose end precedes their start and omits the reversed dates. The shared macOS WebKit test passed in both apps. The test also verifies that a start-only sprint and an end-only version keep their available dates. The work package still links to the exported sprint and version in both cases. The test also verifies that cancelled sprints and versions are excluded and leave no links to the cancelled records.

## GitLab planning export

- GitLab export uses the first eligible milestone when the primary release is cancelled or missing. The shared regression verified that a cancelled release gives way to the next release and that the milestone ID and IID survive reimport. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/13a1535cf92a0cf50bdf7e641cefbb5b8b413ba7). [The shared regression](https://github.com/wekan/weddy/commit/30c6d608f358318aeab5b46d178f51f7e467216d) verifies the same fallback and round trip when the primary release is missing. It passed in macOS WebKit on both apps.

- The GitLab importBoard method honors the Scrum selection in importFields. The shared regression verified that excluding Scrum keeps issues and skips iterations, milestones and their card assignments. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/f5864989b32fbd78045f83795156dbcfc59cbe6f). [The shared regression](https://github.com/wekan/weddy/commit/04e816573c248e31f30114e920aba40d723256d2) verifies that selecting Scrum for the same GitLab, Taiga and Linear inputs creates planning records and card assignments. All three cases passed in macOS WebKit on both apps.

- GitLab export omits dates when an iteration or milestone ends before it starts and preserves the assignment. The test also verifies that one-day iterations and milestones keep both dates and that cancelled planning is omitted. The shared macOS WebKit test passed in both apps.

## Linear CSV export

- Linear CSV export uses the first eligible milestone when the primary release is cancelled or missing. The shared regression verified that a cancelled primary release gives way to the next release and preserves its source milestone ID. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/8531a007b3e8b310b9ca299ce4463db2f532a19a). [The shared regression](https://github.com/wekan/weddy/commit/19543cd66409f2930967170e743739ffd65a0ad6) verifies the same fallback when the primary release is missing. It passed in macOS WebKit on both apps.

- Linear CSV export leaves the cycle name blank when an issue is assigned to an excluded sprint, even if a Cycle custom field contains its old name. The shared cancelled-cycle regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/0af6a856e63b629864d52f19388001ad78e2069e). [The shared regression](https://github.com/wekan/weddy/commit/5bb5e3e5d1cbab99585c2f01b1902ec67d97e070) verifies that missing sprint and release targets also leave planning fields blank while retaining the issue. It passed in macOS WebKit on both apps.

- The shared Linear CSV export test verifies that excluding Scrum leaves cycle numbers, cycle dates and milestone fields blank while keeping the issues. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/98b788b4c7e404fc2fd0e61d92369b834e2db548). [The shared custom field regression](https://github.com/wekan/weddy/commit/28aaedf1631eb4ec682499d83601c27af3ebbbd9) verifies that selecting Custom Fields still exports the stored cycle name without its Scrum assignment. It passed in macOS WebKit on both apps.

- The shared Linear CSV round-trip test verifies that two issues assigned to the same project milestone re-export with its original ID and name. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/53addb5f2d04a4e092878bd74abf1d722efdb510).

- Linear CSV export preserves valid source cycle numbers and reserves them before numbering local sprints. The shared regression verified that both issues from imported cycle 4 export with that number in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/9b04c859d3d01f49e550db99c59dbe4573f3ebf3). [The scoped export regression](https://github.com/wekan/weddy/commit/917eee1aacaa74216b72d49005707e4250ad9a97) verifies that a local sprint receives cycle 2 even when the imported sprint claiming cycle 1 is outside the card selection. It passed in macOS WebKit on both apps. [The collision regression](https://github.com/wekan/weddy/commit/799d2d57d83502d8de0bb147f00ef4c0764e33d5) verifies that two imported sprints claiming cycle 1 receive distinct numbers on export. It passed in macOS WebKit on both apps. [The safe integer regression](https://github.com/wekan/weddy/commit/345d5f59c92958507e18cd2345ca6567e892c04d) verifies that the largest safe number is preserved while an out-of-range value receives a generated cycle number. It passed in macOS WebKit on both apps.

- Linear CSV import combines the first valid start and end dates supplied by issues in the same cycle. The shared regression verified that a later valid end date is kept after an invalid value and that both issues are assigned to the same sprint. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/c7be1a7248067ddb94c053e87a713f2795ca6d8e). [A second shared regression](https://github.com/wekan/weddy/commit/b67de6e336559038a4cd37bf10c57de49d948a36) verifies that reversed dates split across issues are reported and omitted while both issues keep their sprint assignment. It passed in macOS WebKit on both apps.

- Linear CSV import preserves a valid cycle date when the other date is malformed and identifies the omitted date in the import report. The shared regression verified a valid start and invalid end in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/281ef877ee6189f8f724f4f0762214c56d3cb319).

- The Linear CSV import form lets users omit Scrum planning while keeping issues. The shared regression verified that clearing Scrum settings skips cycles, milestones and their card assignments. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/c85e85abe6b8d7f5fbc2e0626368112b4a8682e8). The importBoard method honors the same Scrum selection when importFields is supplied. [Shared method tests](https://github.com/wekan/weddy/commit/069e26a74954b11bea01de0addb574dd8b632ada).

- Linear CSV preserves imported Linear milestone IDs and uses local IDs for releases created locally. The Linear CSV import and export test also verifies that reimport restores the original milestone ID and the card’s release assignment. The shared macOS WebKit test passed in both apps.

- If a cycle ends before it starts, Linear CSV leaves both dates blank and preserves the cycle assignment. The same test verifies both dates for a one-day cycle and preserves the available date when only one is set. The shared macOS WebKit test passed in both apps.

- Linear CSV skips cancelled sprints and releases. Planned cycles retain their dates and are numbered consecutively, and planned milestones retain their card links. The shared macOS WebKit test passed in both apps.

## Jira fix version export

- Single-card Jira exports include fix-version start dates. The shared macOS WebKit test verified that reimport restores the date in both apps.

- A shared macOS WebKit test verified that unassigned planned and released Jira versions survive a board export and reimport with their IDs, dates and notes. The catalog is omitted when Scrum is excluded. The same test verifies that a single-card Scrum export includes the card’s assigned fix versions and omits the board-wide catalog.

- Jira exports restore fix versions from labels on older imports and preserve their order. Existing Scrum release assignments take precedence. The shared export test also verifies that Scrum assignments take precedence, matching legacy labels are omitted, and unrelated legacy labels are retained. The shared round-trip test passed in macOS WebKit.

- A shared macOS WebKit test verified that Jira export preserves the order of planned and released fix versions on the same issue, along with their release status and dates. The planned version uses its planned finish date, and the released version falls back to its actual release date when no planned finish is set.

## Taiga sprint export

- The Taiga JSON import form lets users omit Scrum planning while keeping stories. The shared regression verified that clearing Scrum settings skips milestones, sprint assignments and backlog ranks. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/9f1db98b8f981589e36483bdd1697d3708c2e69a). The importBoard method honors the same Scrum selection when importFields is supplied. [Shared method tests](https://github.com/wekan/weddy/commit/069e26a74954b11bea01de0addb574dd8b632ada).

- The shared Taiga import test verifies that a valid sprint start date is retained when the end date is malformed, and that the report identifies the invalid end date field. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/c42d73b863b16a4db157cca8243fee574ef823c2).

- The shared Taiga test verifies that import retains the story assignment when reversed sprint dates are omitted, and re-export leaves out the undated milestone. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/e5576cb95e3600d377c82dec284e64e963745cf4).

- Taiga imports preserve planned sprints with reversed date ranges, omit the invalid dates and explain the omission in the import report. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/5ac1d10b9ef07b000be89cee42d5f08d7b08f74d).

- The shared Taiga import test verifies that a nested reference with a stale slug is reported and leaves the story in the backlog, even when its name matches a current milestone. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/e02467386bbdbd6ee797b1eb48bf5235d311b4a1).

- Taiga imports resolve milestone references supplied as objects. A supplied slug takes precedence over the name, so an older name can still resolve to the correct sprint. Both shared Taiga regressions passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/6d8f8b475d1669296a00dff7da760a7f4b6fae1a).

- The shared Taiga import test verifies that distinct open milestones with a duplicate slug remain assignable by name, while a story using the ambiguous slug stays in the backlog. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/8662d5ebeeda10f3890a707739e57fabb13c2ff1).

- Taiga imports leave stories with an ambiguous milestone slug in the backlog and include the original slug in the import report. The shared regression passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/e33a8f014da9ffc0a35b72ba093489fb8acf04fe).

- Taiga imports resolve story sprint assignments by milestone name or unique slug. The two shared Taiga import and round-trip cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/3266e9f669d0f4111a451ddaed1cca1539498752).

- Taiga milestones retain the same names and slugs in full-board and scoped exports, even when a milestone outside the scope reserves a conflicting slug. Both shared Taiga regressions passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/315efc5ed583ddcc06ee08449a4c863bdee06ea1).

- The shared Taiga export test verifies that selecting a card assigned to a cancelled sprint produces no milestone and leaves the exported backlog disabled. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/ff774e673342758a306633b4cf75861bf6ddce0a).

- Scoped Taiga exports include only milestones referenced by exported cards. The two shared Taiga regressions passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/9a94fa5b1f8c8191d29bd7dab8f0f501072dc4ba).

- Taiga exports reserve original milestone slugs before generating new ones, so an earlier sprint cannot take the slug of a later imported milestone. Both shared Taiga regressions passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/f3952fe3422ed08e672f65c829fe5a088dc3307d).

- Taiga milestone exports keep generated slugs within 50 characters when duplicate names require a suffix. The shared round-trip passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/b98e1525c398eee836555647b60571f61c674a6e).

- Taiga export omits sprints whose finish date precedes their start date. A sprint starting and finishing on the same calendar day exports with its card milestone link. The shared macOS WebKit regression passed in both apps.

- A shared macOS WebKit test verified distinct Taiga milestone names and slugs for same-named sprints and confirmed that each card retains its own milestone link. Reimporting two planned milestones restored both sprints and each card’s corresponding assignment. A second export retained the restored milestones’ names, slugs and date ranges. When milestones claimed the same source slug, the export retained it once and assigned distinct slugs to the others. A closed milestone without snapshots was reported as skipped, and its card returned to the backlog.

- Enabled the shared test verifying that dated sprints and card milestone links appear only when Scrum is selected. Cancelled and undated sprints were omitted, and their cards had no milestone links. It passed in macOS WebKit in both apps.

## Bulk export

- A shared macOS WebKit test verified distinct Excel worksheet names for bulk-exported boards whose titles differ only by letter case or become identical after truncation. The Unicode case verified that truncation and numbering keep emoji intact within the 31-unit worksheet name limit.

- A shared macOS WebKit test verified that repeated board IDs in a bulk request produce one Excel sheet and one Markdown ZIP entry for the selected board.

- A shared macOS WebKit test verified that Excel and Markdown bulk requests targeting only an inaccessible board return HTTP 404 with an empty skipped list and do not disclose the board title.

- A shared macOS WebKit test verified that selecting only an assigned-cards-only board returns HTTP 404 with “No board to export” and no Excel or Markdown download. The response now includes the skipped board and reason, matching WeKan’s bulk export error format.

- A shared macOS WebKit test verified that disabling exports hides the All Boards export menu and returns HTTP 403 for Excel and Markdown bulk downloads.

- A shared macOS WebKit regression downloaded the Excel workbook and Markdown ZIP from All Boards and verified a named worksheet or Markdown file per board. Both downloads included private boards where the exporter was an active member or co-admin, and omitted an inaccessible private board. Both downloads omitted a board where the exporter could see only assigned cards, and the Markdown ZIP listed it in skipped.txt. Both formats also skipped a board with administrator-only custom fields for an ordinary member. A board with the same restriction was included when the exporter was a co-admin.

- The All Boards export menu explains the workbook and ZIP layouts using WeKan’s translations. Five shared macOS WebKit tests passed for Haitian Creole, Malagasy, Irish, Scottish Gaelic and Igbo.

## Trello import

- A shared macOS WebKit regression verified that a malformed board.json in a multi-board Trello ZIP shows an import error and leaves no partial board.

- The import result lists every board imported from a multi-board Trello ZIP. Shared macOS WebKit tests verified the named board links after standard import, import without mapping, and import with an explicit member mapping. The standard import test also opened both destinations and checked their imported cards. All three cases passed with unrelated JSON metadata in the archive.

- A shared macOS WebKit regression verified that importing a multi-board Trello ZIP without member mapping imports every board and preserves each board’s placeholder card assignments.

- A shared macOS WebKit regression verified that choosing Import without mapping members after filling a Trello preview mapping preserves the source member as a placeholder.

- The existing Trello JSON and ZIP mapping audit cases passed in macOS WebKit. An invalid username is rejected, and a valid mapping assigns the card without granting board access.

- Changing the Trello import source re-enables preview immediately and discards late results and errors from the previous source. A separate macOS WebKit test verified that a late successful response leaves the newer member list intact. All seven shared macOS WebKit tests passed.

- Switching between ZIP, JSON files and pasted JSON clears the previous source and its member mapping preview. All six shared macOS WebKit tests passed.

- Separate translated controls accept Trello JSON and ZIP files. All four shared macOS WebKit tests passed, including placeholder member assignments from both uploads and pasted JSON. A separate shared test verified that the JSON upload preview can map an imported card member to an existing account.

- The Trello import page offers an explicit action to import without member mapping. A shared macOS WebKit test verified that pasted JSON and ZIP uploads preserve the member’s name and card assignment as a placeholder.

- The Trello import page shows WeKan’s localized JSON export steps and import error guidance above the paste field. The shared Corsican macOS WebKit regression passed.

- The import page explains the ZIP archive layout using WeKan’s existing translations. The shared Corsican macOS WebKit regression passed.

## Support page

- [Keep shared swimlane resize handles in view while scrolling](https://github.com/wekan/caddy-wekan-plugin/commit/9f0caed7ba6195297a72e93fb5ee5e855071948c). Shared macOS WebKit coverage checks both edges at the start, halfway and at the end of the scroll range, then resizes from the far edge in both English (left-to-right) and Arabic (right-to-left).

- [Verify that card comments honor plain-link display](https://github.com/wekan/weddy/commit/1c66383a9fbefe1fa6489aa8e64fca756c49cdf1). Shared macOS WebKit coverage checks that formatted comments link to the intended destination and that the plain-link setting preserves the label while removing the link.

- [Copy rendered code blocks from card comments](https://github.com/wekan/caddy-wekan-plugin/commit/d0294106fee9a8a07dbdeb33fb162ace715853c8). Shared macOS WebKit coverage posts a comment, copies its code and verifies confirmation without opening the comment editor. [The test also verifies that ordinary line breaks remain visible alongside rendered code.](https://github.com/wekan/caddy-wekan-plugin/commit/3b5508b5013177a110554746d017ebd11b22a1c9)

- [Verify code copy controls honor plain-source display](https://github.com/wekan/weddy/commit/e04f61fe6a0af2f18eff6ef75181c3c9ba7ac67a). Both apps preserve Markdown fences and omit copy controls in plain-source descriptions, and restore the control when formatted display is enabled again.

- [Report code-copy success and failure](https://github.com/wekan/caddy-wekan-plugin/commit/471caf46b4b2f636aff099a183f7b76f0a020142). The card description announces the outcome and permits another attempt if copying fails. Shared macOS WebKit coverage exercises both clipboard API outcomes. [A separate test copies and pastes a code block using the real WebKit clipboard.](https://github.com/wekan/weddy/commit/f17e40601e217833f0d3fb0befd3cafa962af77d)

- Copy code blocks from card descriptions. Shared macOS WebKit coverage checks the text sent to the clipboard API, including indentation, and verifies that copying leaves the card open without entering edit mode or opening a tab.

- [Verify per-member focus outline preferences](https://github.com/wekan/weddy/commit/b94fff45c151cd83679e4b9ae5f69e909d22f89b). Shared macOS WebKit coverage verifies that the Member Settings switch persists after reload, applies only to the member who changed it, and can be reversed. The test also checks the rendered focus ring on the Board View control for both members.

- [Expose the selected state of Board View settings controls](https://github.com/wekan/caddy-wekan-plugin/commit/609d3eb8c1f87795614d9ed7ffba30403354d606). The shared macOS WebKit regression sets the private default with Enter and checks the pressed state after reopening the settings. The same test uses Space to change and save visibility.

- [Verify headings for Board View settings](https://github.com/wekan/weddy/commit/338b2942f90aca01b541efe1b0f8970d74031a03). Both apps show translated headings above the public and private default and visibility controls, plus the Description column.

- [Verify atomic Board View REST updates](https://github.com/wekan/weddy/commit/6662a6225d5eade0589f870f638b80325dd09254). Both apps save list width, defaults, visibility and order together and preserve all previous settings when a combined request attempts to hide the active default.

- [Advertise supported Board View REST settings keys](https://github.com/wekan/weddy/commit/bfc457de643800adeddb8a2d042746940a60ac7e). Shared coverage verifies that the keys, order and visibility settings describe the same views and that each endpoint accepts its own settings snapshot.

- [Verify stale Board View REST revisions are rejected](https://github.com/wekan/weddy/commit/e11bed660ed358fe18a346e36a81f3001a959bb7). Both apps return HTTP 412 for a stale If-Match header and preserve the more recently saved default.

- [Read and save board view order through REST](https://github.com/wekan/weddy/commit/ef78dc768957f8d784629c18f3f9b65138ef0a87). Shared coverage verifies deduplication, appending omitted views, rejecting unknown keys, and applying saved order within menu groups.

- [Read and save per-view visibility through REST](https://github.com/wekan/weddy/commit/f551f31ddc884930949a63a3cabd7692d2272648). Shared coverage verifies independent audience flags, changing a default and hiding the previous default together, and rejection of requests that hide the active default.

- [Read and save audience board view defaults through REST](https://github.com/wekan/weddy/commit/98caf11bf97bd90c7246e9553d418b0b35a5ed5a). The shared regression verifies both defaults through GET and conditional PUT and checks that an unknown view leaves the saved settings intact.

- Edit board view defaults and visibility from Board Settings. Shared macOS WebKit coverage verifies that a board admin can save Time as the private default, hide Calendar and see the updated Board View menu. [The same regression verifies that a signed-out visitor opens the saved public default and sees only publicly visible views.](https://github.com/wekan/weddy/commit/1631f3af9510196e1ceb8afa81320e3e43be42a0)

- Remember personal Scrum board views. Shared macOS WebKit coverage verifies that choosing Sprints, Product Backlog, Velocity or Sprint Report saves it for that board and that a plain board link reopens it.

- Remember Time as a personal board view. Shared macOS WebKit coverage verifies that choosing Time saves it for the current board and that a plain board link reopens it.

- [Fall back to the board default when a personal view is hidden](https://github.com/wekan/weddy/commit/c9727c560a4003cd136d5138f2b1b963e4f6e29b). The shared macOS WebKit regression verifies that a visible personal view takes precedence and that hiding it leaves the preference saved for later use.

- Use saved audience defaults when opening board links. Shared macOS WebKit coverage verifies that a member without a saved preference opens Time, a signed-out visitor opens Calendar on the same board, and explicit view and card links still work.

- Honor saved visibility in the Board View menu. Shared macOS WebKit coverage verifies that hidden views disappear for board members and headings disappear when their group has no visible views. [A separate regression verifies that signed-out visitors and members of the same public board see their respective view settings.](https://github.com/wekan/weddy/commit/5aff4f8fd705cbe4918e08cc15396d1a0e528ca5)

- Honor saved view order within Board View menu groups. Shared macOS WebKit coverage verifies that a board can reorder its calendar and Scrum views within their groups while the heading order remains fixed.

- Group available views in the Board View menu. The headings use WeKan translations. Shared macOS WebKit coverage verifies heading order, view placement and that clicking a heading leaves the menu open.

- Reset skipped captures in open-ended lazy String Template repeats. Tests cover nested optional captures, empty required iterations, skipped captures in later repetitions and across global matches, and lazy ranges of 2 to 1,200 repetitions with a required delimiter. Shared macOS WebKit tests verify rendering on minicards and in card details. The matcher tests cover the third iteration when the delimiter requires it and preserve the original text when the delimiter is missing. The FreePascal suite passed with PCRE2 loading disabled.

- [Verify String Template captures in an open-ended lazy repeat with three unequal optional terms](https://github.com/wekan/weddy/commit/2915a3524d244e20e069f6e873f3df1d834a4c56). The shared macOS WebKit regression checks the final named capture on minicards and in card details.

- [Verify PCX, PFM and Sun Raster attachment previews](https://github.com/wekan/weddy/commit/b64143723c251d2caf8e1f8c8b655df684d6ea3b). Shared macOS WebKit coverage checks generic uploads, decoded thumbnail dimensions, original download bytes and embedded Excel previews.

- [Verify History replay for label edits through cross-board mirrors](https://github.com/wekan/weddy/commit/94179cd8bb72b4b5cff8851cfa96dc31ad4cc0d6). The shared macOS WebKit regression checks that History records the edit on the source board and undo and redo update the source card. [The regression also verifies the source History summary when the mirror removes the last label.](https://github.com/wekan/weddy/commit/1cf5af036268c291bacb5c1fb095f1155719f26a)

- Preserve translucent colors in WebP thumbnails. Use lossless WebP when a thumbnail contains transparency. The shared macOS WebKit regression checks decoded color and opacity for QOI, farbfeld and PAM.

- [Verify portable raster previews in Excel exports](https://github.com/wekan/weddy/commit/f726af87b0ec72bd9a3a5db528321d9433b5f96a). The shared macOS WebKit regression adds XBM, PAM and TGA uploads and checks that the board workbook embeds previews for all seven valid uploads while excluding the damaged QOI.

- Verify generic QOI, farbfeld, WBMP and PPM uploads in shared macOS WebKit coverage. The test checks decoded thumbnail dimensions and byte-for-byte original downloads, including a damaged QOI upload.

- Verify the PDF thumbnail route with Poppler. Both apps use pdftoppm when installed and fall back to sips on macOS. Shared macOS WebKit tests with Poppler 26.12.0 verified private thumbnails, damaged and oversized document fallback, and unchanged download bytes. Separate macOS runs verified the sips fallback.

- Prevent duplicate mirrors in the card composer. Shared macOS WebKit coverage verifies that the picker hides already-mirrored sources and simultaneous submissions create only one mirror.

- Filter the linked-card picker by swimlane and list, and sort card titles alphabetically with natural numeric ordering. Shared macOS WebKit coverage checks both filters, the sort order, and selection resets when the source board changes.

- Link whole boards from the card composer. The Link button and Done with an empty card selection can create a board link. Shared macOS WebKit tests verify creation, duplicate prevention, and self-link prevention.

- [Verify source-label permissions on cross-board mirrors](https://github.com/wekan/weddy/commit/c17bf6c3e871d006c1ea267fbff4071622a68fda). Shared macOS WebKit coverage verifies that the label picker uses the source board and that a read-only source membership preserves label visibility while denying edits.

- Synchronize labels between source cards and their mirrors. Shared macOS WebKit coverage verifies that a source label appears on a same-board mirror and that removing it through the mirror updates the source card.

- Choose linked card sources across editable boards. Shared macOS WebKit coverage verifies cross-board mirrors, excludes read-only source boards, and checks that changing source boards clears the selected card.

- Link existing cards from the same-board composer. Shared macOS WebKit coverage verifies that the Link popup creates a mirror of the chosen card and that submitting an empty choice does not create a board self-link.

- Return the WeKan error code for invalid linked-card sources. Shared macOS WebKit coverage verifies creating a same-board mirror through REST and rejecting a mirror as the source of a second link.

- Verify card-number allocation when adding cards from the browser. Shared macOS WebKit coverage checks that a board with an older counter and an existing card numbered 500 assigns 501 and 502 to the next two cards.

- Apply the webhook pause setting to HTML4 board navigation and direct editor requests. The macOS WebKit regression verifies that the board hides the editor entry, the authenticated editor returns 404 while paused, and the same session can open it again after re-enabling webhooks. The HTML4 test runs with JavaScript disabled.

- Expose Turn off all webhooks in Admin Features. Shared macOS WebKit coverage verifies that the switch persists, refuses new webhook writes, preserves saved webhooks, and restores the board menu when switched off.

- Place Flow visibility switches in Admin Panel Settings → Features to match WeKan. Verified from the Features pane in both apps on macOS WebKit.

- Add site-wide Flow field visibility switches to Appearance. Shared macOS WebKit coverage verifies that hiding or restoring each Flow field updates open cards and minicards in another browser session. Both test manifests now include the full upstream Flow fields spec.

- Edit Class of Service in opened cards. Shared macOS WebKit coverage verifies editing all four Flow fields together, refusing a second open Expedite card, and freeing the Expedite slot by clearing the first card.

- Edit WSJF components in opened cards. Shared macOS WebKit coverage verifies score recalculation on the card and minicard, clearing an individual component, and rejection of off-scale values.

- Edit MoSCoW priority in opened cards. Shared macOS WebKit coverage verifies all four priorities, clearing the priority, minicard updates, and rejection of an invalid value.

- Edit the Blocked field in opened cards. Shared macOS WebKit coverage verifies blocking a card, saving its reason, updating the minicard, and clearing the block.

- Open Markdown card links from editable descriptions in the same tab. The upstream macOS WebKit test passed in both apps.

- Match the WeKan Creator toggle in minicard settings. The upstream macOS WebKit test verifies that older boards show the creator avatar only after the user enables it.

- Run the upstream regression for Flow fields hidden by default. The shared macOS WebKit test verifies that Blocked, Class of Service, MoSCoW, and WSJF stay hidden in card details until the board enables them.

- Render the Add List icon in list headers. Shared macOS WebKit coverage verifies the icon, accessible name, and inline list creation.

- Render the minicard checklist count icon. Shared macOS WebKit coverage verifies the checkbox icon and the count updating when an item is completed.

- Render both voting icons on minicards. Shared macOS WebKit coverage verifies both icons, their respective counts, and the board setting that hides the badge.

- Render location, activity and Planning Poker minicard icons. Shared macOS WebKit coverage verifies all three icons and checks that location and activity stay hidden until enabled.

- Render Story and Task minicard icons. Shared macOS WebKit coverage verifies that the badges show distinct icons and that cards without a kind show neither badge.

- Render WeKan dependency icon choices on minicards. Shared macOS WebKit coverage verifies that all 16 dependency icon choices render.

- Render the default minicard dependency icon. Shared macOS WebKit coverage verifies that adding a dependency shows the link icon and count and removing it clears the badge.

- Render the forecast chart icon on minicards. Shared macOS WebKit coverage verifies that the enabled badge shows the chart icon with five finished cards and disappears with four.

- Render the numeric sort icon on minicards. Shared macOS WebKit coverage verifies that the icon and sort number appear when both board sorting settings are enabled.

- Render the Flowtime minicard icon. Shared macOS WebKit coverage verifies that enabled Flowtime badges show a lightning icon and interruption count while the timer is active.

- Render at-risk minicard warning icons. Shared macOS WebKit coverage verifies that overdue cards show a warning triangle and completing the due date removes it.

- Render class-of-service and WSJF minicard icons. The shared macOS WebKit test passed in both apps for regular cards and readable linked cards.

- Verify all six Persian minicard checklist fold variants after the browser goes offline, returns online and reloads the board. The shared macOS WebKit test passed in both apps.

- Verify six shared minicard checklist fold cases on Persian boards. Both apps passed on macOS WebKit, covering linked cards, multiple checklists, 300 earlier folds, and both swimlanes with shared list headers.

- Render minicard issue-type icons using character fallbacks. The shared macOS WebKit test passed in both apps for Bug, a custom issue type, and a card with no issue type. A second shared test verifies that Board Settings hides the badge across a reload and restores the icon when re-enabled.

- Verify all 17 manifest-selected attachment thumbnail cases on macOS WebKit in both apps. The document fallback regression scrolls each lazy-loaded tile into view before checking its extension.

- Show first-slide text thumbnails for supported legacy PowerPoint attachments. The shared macOS WebKit test passed in both apps for private previews, fallback for damaged presentations and byte-for-byte original downloads. The preview font covers printable ASCII.

- Show first-worksheet thumbnails for supported legacy BIFF8 Excel attachments. The shared macOS WebKit test passed in both apps for private previews, fallback for damaged workbooks and byte-for-byte original downloads. The preview font covers printable ASCII.

- Show text thumbnails for supported legacy Word attachments. The shared macOS WebKit test passed in both apps for private previews, fallback for encrypted Word documents and byte-for-byte original downloads. The preview font covers printable ASCII.

- Decline DXF thumbnails for incomplete polylines. The shared macOS WebKit test passed in both apps and verifies the original bytes remain downloadable.

- Verify original downloads remain byte-for-byte intact when DXF and PDF attachments exceed their 2 MiB and 16 MiB thumbnail limits. The shared macOS WebKit test passed in both apps.

- Render model geometry from ASCII DXF attachments in the card gallery. The shared macOS WebKit test passed in both apps for private thumbnails and the extension fallback for binary DXF. It also verifies that a generic DXF attachment renders model-space geometry without paper-space geometry and retains its exact original bytes.

- Limit simultaneous PDF thumbnail conversions to two, matching Weddy. Renderer or file errors leave the attachment available through its original download route. Both PDF thumbnail regressions passed on macOS WebKit.

- Show PDF previews for generic uploads with a PDF extension. The shared macOS WebKit test passed in both apps for an uppercase PDF extension and verified that the preview uses the first page’s aspect ratio and the original download retains both pages.

- Show PDF thumbnails in the card gallery. The shared macOS WebKit test passed in both apps for private previews, extension fallback after a failed render and the board preview setting. A signed-in nonmember receives 404 even when supplying the preview ETag.

- Render first-page thumbnails through the private PDF attachment route. The shared macOS WebKit test passed in both apps for valid PDFs, damaged PDFs and anonymous access. macOS uses sips. Other hosts require pdftoppm.

- Show document extensions when thumbnails are unavailable. The shared macOS WebKit test passed in both apps for PDF, DXF and legacy Office attachment tiles and download links.

- Verify all nine committed raster attachment tests on macOS WebKit in both apps, including private download behavior, thumbnail fallbacks and Excel embedding. The test manifests name these cases explicitly.

- Preview BMP attachments uploaded as image/x-bmp. The shared macOS WebKit test passed in both apps for thumbnails, three Excel previews and original downloads across generic and legacy BMP MIME types.

- Preview JPEG attachments uploaded as image/x-jpeg. The shared macOS WebKit test passed in both apps for thumbnails, three Excel previews and original downloads across image/jpg, image/x-jpeg and image/pjpeg.

- Verify thumbnails and Excel embedding for valid uploads using standard PNG, JPEG, GIF and BMP MIME types. The shared macOS WebKit test passed in both apps and confirmed four embedded images and byte-for-byte original downloads.

- Verify Excel omits damaged uploads with standard image MIME types. The shared macOS WebKit test passed in both apps for invalid BMP, PNG, JPEG and GIF uploads with standard MIME types and verified that original downloads preserve their bytes.

- Verify fallback downloads for damaged images with legacy MIME types. The shared macOS WebKit test passed in both apps for invalid BMP, TIFF, PNG and JPEG uploads and verified that Excel omits damaged files while original downloads preserve their bytes.

- Preview JPEG attachments uploaded as image/jpg. The shared macOS WebKit test passed in both apps for thumbnails, Excel embedding and byte-for-byte original downloads.

- Recognize the legacy PNG MIME type for previews. The shared macOS WebKit test passed in both apps for thumbnails, Excel embedding and byte-for-byte original downloads.

- Verify previews for uploads using the legacy TIFF MIME type. The shared macOS WebKit test passed in both apps for thumbnails, Excel embedding and byte-for-byte original downloads.

- Verify previews for generic and Windows bitmap uploads. The shared macOS WebKit test passed in both apps for thumbnails, both embedded Excel previews and byte-for-byte original downloads.

- Preview JPEG attachments with JFIF and JPE extensions. The shared macOS WebKit test passed in both apps for generic uploads, thumbnails, Excel embedding and byte-for-byte original downloads.

- Use Boolean completion values in Vikunja archives. The shared macOS WebKit test passed in both apps and verifies Boolean completion, numeric priority, bounded progress and escaped custom notes.

- Export selected custom fields in Wrike workbooks. The shared macOS WebKit test passed in both apps and verifies normalized priority, duration, typed values and reserved columns.

- Export selected custom fields in Businessmap workbooks. The shared macOS WebKit test passed in both apps and verifies normalized priority, typed values, parent card IDs and reserved columns.

- Map selected priority, estimated hours and completion fields into Teamwork workbooks. The shared macOS WebKit test passed in both apps and verifies priority, minute rounding and completion status.

- Export selected custom fields in monday.com workbooks. The shared macOS WebKit test passed in both apps and verifies the Priority column, native zero and false cells, and suppression of reserved columns.

- Map selected Progress, Priority and Completed By fields into Planner workbooks. The shared macOS WebKit test passed in both apps and verifies the late flag and completion cells.

- Include selected custom fields in Mailbox and Evernote exports. The shared macOS WebKit test passed in both apps for custom fields alone, descriptions alone, and both together.

- Verify that Pivotal Tracker CSV exports retain a lone iteration start or end date and omit cancelled iterations. The shared macOS WebKit regression passed in both apps.

- Open Export all boards in a localized popup in the HTML5 view. The shared macOS WebKit tests verify the workbook and ZIP explanations in Haitian Creole, Malagasy, Irish, Scottish Gaelic and Igbo.

- Verify that restoring a cleared card cover from History removes the current cover and records the previous attachment and cleared value. The shared macOS WebKit test passed in both apps.

- Verify that History redo of a checklist item move preserves a newer item position and succeeds once the expected position returns. The shared macOS WebKit test passed in both apps.

- Verify redo of checklist item reordering from History. The shared macOS WebKit regression checks both item positions after undo, redo and explicit restore.

- Validate advanced expressions before applying saved filters. The shared macOS WebKit suite passed all 135 checks in both apps, covering preset ownership, board access and rejection of invalid expressions in 67 locales.

- Verify saving, applying, replacing and deleting localized board filter presets. All 67 locale cases passed in both apps on macOS WebKit.

- Keep keyboard focus on people and due-date filters after a board redraw. The shared keyboard-filter test passed in both apps on macOS WebKit.

- Verify literal card text filtering and board access. The shared macOS WebKit test passed in both apps. Text filtering checks the checklist item’s board as well as the checklist’s board.

- Verify that switching to Calendar preserves the direct-subtasks filter. Both apps passed the macOS WebKit test for a direct subtask stored through parentIds, with the parent and grandchild excluded from events.

- Keep list-age and parent filters when switching calendar views. The focused macOS WebKit test passed in both apps and verifies the list-age filter still excludes older cards from Calendar events.

- Reject invalid list ages when saving filter presets. An invalid age leaves the saved preset intact. The focused macOS WebKit test passed in both apps with zero, fractional and above-limit ages.

- Refresh list-entry time when undo or redo changes a card’s list. The focused History browser regression passed in both apps on macOS WebKit, verifying a fresh entry timestamp after both undo and redo.

- Run the shared list-age filter regression. It passed in both apps on macOS WebKit, covering old cards, unknown entry dates, title edits, moves and clearing the filter.

- Record list-entry time when a card is created. The focused macOS WebKit test passed in both apps and verifies the stored timestamp and visibility under a one-day list-age filter.

- Verify list age after a cross-board move. The focused macOS WebKit test passed in both apps and confirms the moved card is treated as newly entered while old cards already in the destination list stay hidden.

- Refresh list-entry timestamps during board bulk moves. Cards already in the destination list keep their entry times. The focused macOS WebKit test passed in both apps and verifies the resulting list-age filter.

- Refresh list-entry timestamps when cards change lists. The focused test passed in both apps on macOS WebKit. It verifies that a REST title edit preserves the timestamp and moving a card away and back makes it visible under the list-age filter.

- Hide older cards in a selected list and save the filter as a preset. Cards in other lists and cards with unknown entry dates stay visible. All four shared preset tests passed in both apps on macOS WebKit.

- Verify that presets created in WeKan with multiple parents restore every selected parent. The focused macOS WebKit test passed in both apps using a WeKan-format saved preset.

- Select and save multiple parent cards in board filters. The filter shows direct subtasks of any selected parent. All five shared parent-filter and preset browser tests passed in both apps on macOS WebKit.

- Include legacy parentIds relationships in the Subtasks filter. Both apps find direct subtasks and show valid parent choices for cards stored with parentId or parentIds. The board-admin and read-only-member cases passed on macOS WebKit.

- Save and restore parent-card selections in board filter presets. All three shared preset browser tests passed in both apps on macOS WebKit, including restoring the direct-subtasks filter after clearing it.

- Keep the Subtasks filter active when a card has no children. The selected parent stays available to clear in the sidebar. The empty-result, board-admin and read-only-member cases passed in both apps on macOS WebKit.

- Open the parent filter from the card’s Subtasks menu. Board admins and read-only members can close the card and show its direct subtasks without changing any cards. Both shared browser cases passed on macOS WebKit.

- Filter board cards by their direct parent in the sidebar. The focused macOS WebKit test passed in both apps. The filter survives reload and clearing it restores the board view.

- Verify checklist folding on linked minicards in right-to-left layouts. Both apps passed the macOS WebKit test for saving and restoring a linked minicard’s fold state independently of the source card.

- Verify that minicard checklist folds persist on right-to-left boards. The focused macOS WebKit test passed in both apps and checks collapse and expansion across reloads on a Persian board with shared list headers.

- Allow sidebar edits to filters loaded from board links. The focused test passed in both apps on macOS WebKit and verifies removing a linked member filter and switching a linked label from included to excluded.

- Support member usernames and label names in board filter links. Unknown values clear only the affected filter. The new browser case and all three existing assignee URL cases passed in both apps on macOS WebKit.

- Keep assignee username filters after refreshing a board. Both apps resolve the signed-in member and other active members by username, and clear unknown assignee filters. All three WeKan regression cases passed in both apps on macOS WebKit.

- Offer to save unsaved card descriptions on Escape. Members can enable the prompt in Change Settings. The focused macOS WebKit test passed in both apps and verifies both discarding a draft and saving it across a reload.

- Show list card counts on compact mobile lists before opening them. The member threshold applies to compact and expanded lists. Verified in both apps on macOS WebKit.

- Show list card counts above each member’s chosen threshold. Members can set the minimum in Change Settings. A list with exactly the threshold number of cards keeps its count hidden. Verified in both apps on macOS WebKit.

- Expose the private-only board setting in Appearance. The board page hides existing public and instance boards while the setting is active, and the visibility picker offers only Private. The two board policy browser tests passed in both apps on macOS WebKit.

- Let site admins restrict board creation from Appearance. Both apps use the shared board creation setting. The focused macOS WebKit test verifies that enabling it hides creation controls for regular users and clearing it restores them.

- Translate Appearance controls using the shared WeKan catalogs. Use the translated All Boards visibility group and system-wide announcement label. All nine Support, Accessibility and Appearance browser tests passed in both apps on macOS WebKit.

- Customize private and public descriptions in the board visibility picker. Instance admins can set the descriptions in Appearance. Clearing either field restores the translated default. Verified in both apps on macOS WebKit.

- Show member avatars on opted-in All Boards tiles. Board admins can enable avatars from the board menu. The instance Appearance setting hides and restores them across boards. Verified in both apps on macOS WebKit.

- Let board admins enable per-list card counters on All Boards. The focused test passed in both apps on macOS WebKit and verifies that the board menu can enable counters and that the instance-wide setting still controls their visibility.

- Show per-list card counters on opted-in board tiles. The focused test passed in both apps on macOS WebKit and verifies that the administrator can hide and restore counters on All Boards.

- Verify restoration of the board activities section. The focused test passed in both apps on macOS WebKit and verifies that clearing the instance setting restores the Activities section while preserving the saved board preference.

- Allow site admins to hide the board activities section. The focused test passed in both apps on macOS WebKit and verifies that the instance setting hides the board sidebar section while preserving each board’s saved setting.

- Edit and display instance announcement titles. The focused test passed in both apps on macOS WebKit and verifies that a title-only edit redisplays a dismissed notice.

- Verify stale dismissals preserve updated announcements. The focused test passed in both apps on macOS WebKit and verifies that dismissing a previous version leaves the updated notice visible.

- Persist per-user dismissal of instance announcements. The focused test passed in both apps on macOS WebKit and verifies dismissal persists after reload, applies only to the current user, and clears when the notice changes.

- Configure instance announcements from Admin Appearance. The focused test passed in both apps on macOS WebKit and verifies admin-only saves, Markdown rendering for signed-in members, and removal when disabled.

- Verify unsupported logo files leave the selection intact. The focused test passed in both apps on macOS WebKit and checks that rejecting a text file leaves the selected PNG available to save.

- Select local logo images in Admin Appearance. The editor saves selected images as data URLs. The focused macOS WebKit test passed in both apps and verifies PNG selection and rendering on the sign-in page and header.

- Choose contrasting text for sign-in instructions. The focused test passed in both apps on macOS WebKit and verifies white text on a dark background and black text on a light background.

- Apply the sign-in background to the entire page. The focused test passed in both apps on macOS WebKit and verifies the computed page background color and the invalid-value fallback.

- Use the configured product name for sign-in logo alternative text. The focused test passed in both apps on macOS WebKit and verifies the signed-out logo uses the same product name as the header logo.

- Configure the instance product name from Admin Appearance. The focused test passed in both apps on macOS WebKit and verifies the custom name in the sign-in browser title and header logo alternative text.

- Show configured Help in the member menu. The focused test passed in both apps on macOS WebKit and verifies the saved destination and new-tab behavior.

- Configure the custom Help destination. The focused test passed in both apps on macOS WebKit and verifies the saved destination and external link attributes in the signed-in header.

- Verify rendered sign-in background and invalid color fallback. The focused test passed in both apps on macOS WebKit and checks the computed color before and after an invalid stored value.

- Configure sign-in background color from Admin Appearance. The focused test passed in both apps on macOS WebKit and verifies the saved hexadecimal color on the anonymous sign-in page.

- Verify the rendered header logo height. The focused test passed in both apps on macOS WebKit and checks the computed image height.

- Configure header logo height from Admin Appearance. The focused test passed in both apps on macOS WebKit and verifies the saved height on the header image.

- Configure logo destinations from Admin Appearance. The focused test passed in both apps on macOS WebKit and verifies the saved HTTP or HTTPS links on the sign-in and header logos.

- Verify header logo rendering and visibility. The focused test passed in both apps on macOS WebKit and verifies that the board header renders the saved URL and omits the logo when Hide Logo is enabled.

- Edit login and header logo URLs from Admin Appearance. The focused macOS WebKit test passed in both apps and verifies the saved header URL and the sign-in image URL in the anonymous response.

- Keep configured sign-in text visible after a failed login. The shared macOS WebKit test passed in both apps and verifies that the page shows both the login error and the configured Markdown instructions.

- Configure sign-in page text from Admin Appearance. The shared macOS WebKit test passed in both apps and verifies saving the text and rendering it as Markdown on the anonymous sign-in page.

- Link to the saved Support page from its editor. The shared edit-to-preview check passed in both apps on macOS WebKit.

- Link to the saved Accessibility statement from its editor. The shared edit-to-preview check passed in both apps on macOS WebKit.

- Offer an Accessibility statement draft. The editor inserts section prompts into empty content and preserves existing text. All four shared Support and Accessibility tests passed in both apps on macOS WebKit.

- Edit the Accessibility statement from Admin Appearance. Site admins can enable the statement and save its title and content. All four shared Support and Accessibility tests passed in both apps on macOS WebKit, including refusal of a regular member’s save.

- Link to Accessibility from the board sidebar. The shared macOS WebKit tests passed in both apps and verify that the sidebar link opens the enabled statement and is absent when the statement is disabled.

- Render the configured Accessibility page. The shared macOS WebKit test passed in both apps and verifies the configured title and statement, signed-out redirects and the disabled state.

- Display the configured Support page heading. The shared Support tests passed in both apps on macOS WebKit and verify the visible heading and private title visibility.

- Verify private Support responses omit the configured title and text. The shared Support tests passed in both apps on macOS WebKit. Signed-out responses show the sign-in message and omit the private title and text.

- Show a message when Support content is empty. The shared Support tests passed in both apps on macOS WebKit.

- Edit Support settings from Admin Appearance. Site admins can set enablement, public visibility, the title and content. Both shared Support tests passed in both apps on macOS WebKit.

- Link to Support from the member menu. The shared macOS WebKit test passed in both apps and verifies navigation when Support is enabled and link removal when it is disabled.

- Render the configured Support page with public and signed-in visibility controls. The shared macOS WebKit test verifies that private text is omitted from anonymous responses and disabled content stays hidden.

## Database health probe

- Verify that the isolated test server returns an empty HTTP 503 with caching disabled while the tenant database directory is unavailable, then returns HTTP 200 after the directory is restored.

- Add an anonymous `/healthz` endpoint. The upstream health probe spec passed in both apps on macOS WebKit.

## List Sync and card copies

- Preserve card sort values on REST list copies. All seven shared List Sync copy tests passed in both apps on macOS WebKit, including preservation of fractional sort values when the destination list already exists.

- Preserve card order on REST swimlane copies. All seven shared List Sync copy tests passed in both apps on macOS WebKit, including preservation of card sort values when the first swimlane includes legacy cards.

- Preserve source list order on REST swimlane copies. The focused test passed in both apps on macOS WebKit and verifies that the copied lists retain their original sort values.

- Accept empty REST copy bodies and reject invalid JSON options. All seven shared List Sync copy tests passed in both apps on macOS WebKit. The new case verifies that malformed JSON and invalid option types return HTTP 400 without creating a list.

- Place subtasks from outside the copied swimlane in their copied parent’s list. The focused test passed in both apps on macOS WebKit. It verifies the destination list and parent ID when the source subtask belongs to a list in a different swimlane.

- Verify unrelated cards stay outside REST swimlane copies. The focused test passed in both apps on macOS WebKit. A cross-swimlane subtask follows the copied parent, while an unrelated card in the same list stays on the source board.

- Keep subtasks linked to their copied parents on REST swimlane copies. The focused test passed in both apps on macOS WebKit and verifies that a subtask from another swimlane follows its copied parent.

- Keep REST swimlane copies within the selected swimlane. The copy includes legacy cards without a swimlane when copying the first swimlane and skips cards assigned to other swimlanes. All six shared tests passed in both apps on macOS WebKit.

- Add REST swimlane copies with optional titles and numeric positioning. All six shared List Sync copy tests passed in both apps on macOS WebKit. Copied lists get fresh credential identities and cards retain local content with source bindings detached.

- Skip archived cards when copying lists through REST. All five shared List Sync copy tests passed in both apps on macOS WebKit.

- Reuse and reposition same-title destination lists on cross-board REST copies. The five shared List Sync copy tests passed in both apps on macOS WebKit. The matching list keeps its credential identity and copied cards retain local content with detached source bindings.

- Honor numeric positions when REST list copies create a new list. The shared macOS WebKit spec passed in both apps and verifies that position zero places the copy before the original.

- Preserve card swimlanes on same-board REST list copies without a destination swimlane. All four shared List Sync copy tests passed in both apps on macOS WebKit.

- Add the REST list-copy route for creating a new list. All four shared List Sync copy tests passed against WeLite on macOS WebKit, including fresh credential identities and detached card bindings on REST copies.

- Verify List Sync copy isolation in macOS WebKit. All three manifest cases passed, covering REST card copies, standalone list copies and cross-board swimlane copies.

- The shared macOS WebKit test verified cross-board swimlane copies. The copied list gets a fresh credential identity, the copied card retains local content, and private credentials and Jira bindings stay on the source.

- Standalone list copies get a fresh List Sync credential identity. The shared macOS WebKit test verified that copied cards keep local content and the original list retains its private credential and Jira bindings.

- The shared macOS WebKit test verified that a copied board’s list gets a fresh List Sync credential incarnation and that the credential record remains attached to the original list.

- The shared macOS WebKit regression also verified that full board copies preserve local card content while leaving Jira source tracking fields on the original.

- Same-board and cross-board REST card copies retain local content and leave List Sync bindings and source tracking fields on the original card. The shared macOS WebKit regression passed in both apps.

## String Template capture rendering

- Enabled the upstream String Template wide-repeat spec in the shared browser manifest. Both macOS WebKit cases passed, covering fixed and nullable repeat captures.

- Verified the named capture in an open-ended lazy sequence with optional terms of 600 and 601 characters. The matcher suite passed with and without PCRE2, and the shared browser case passed in both apps.

- Bound lazy nullable expansion using the minimum consuming width of optional terms. A 1,000-iteration upper bound with two optional 600-character terms passed in the portable matcher and in macOS WebKit. The open-ended form also passed with and without PCRE2 and in the 20-case shared macOS WebKit suite.

- Verified that an open-ended lazy nullable sequence returns both nested named captures from the final consuming iteration. The same pattern preserves the input when its required suffix is absent. The matcher suite passed with and without PCRE2, and the shared browser case passed in both apps.

- Verified that an empty required iteration in an open-ended lazy sequence preserves the earlier named capture. The portable and browser regressions both passed. They also verified that a third consuming iteration updates the capture when needed to reach the suffix.

- The portable matcher supports open-ended lazy repeats of nullable sequences within its expansion budget. A case with two required iterations and a named capture passed with and without PCRE2, and all 14 shared macOS WebKit cases passed in both apps.

- Bound expansion for lazy nullable sequences by subject length. A 1,000-iteration upper bound with two required iterations and a named capture passed in the portable matcher and in the shared macOS WebKit case.

- The portable matcher supports bounded lazy repeats of nullable sequences. The regression verifies a range of 2–20 iterations with two optional terms, a required suffix and a named capture that preserves its original case. The matcher suite passed with and without PCRE2, and all 12 shared browser cases passed in macOS WebKit in both apps.

- The shared macOS WebKit test verified a 10,000-iteration nullable range with a 600-character named capture on minicards and in card details. The capture retained the original letter case.

- Ten shared macOS WebKit tests passed, including greedy and lazy ranges of 1,199–1,200 iterations where a required suffix forces 1,199. Both card views rendered the final named capture.

- All eight shared macOS WebKit cases passed, including display of the final named capture across a 10,000-character input on minicards and in card details.

- The shared macOS WebKit suite passed all seven cases, including lazy alternatives of different widths in an open-ended nullable repeat on minicards and card details. This alternatives case uses PCRE2.

- An empty final required iteration clears stale captures from a preceding consuming iteration for supported nullable groups. Normal and portable harnesses and the six shared macOS WebKit cases passed.

- The portable matcher preserves consuming captures after multiple required iterations of a supported open nullable body. Normal and portable harnesses and all five shared macOS WebKit cases passed.

- Unanchored open-ended nullable repeats with one required iteration preserve the preceding consuming captures without a punctuation delimiter. The normal and portable harnesses and the four shared macOS WebKit cases passed.

- Unanchored open-ended nullable repeats followed by a punctuation delimiter preserve the preceding consuming captures. The normal and portable harnesses and the shared macOS WebKit test passed, including preservation of surrounding text.

- Anchored open-ended nullable repeats preserve the previous consuming capture when an optional final iteration is empty. The regex harness passed in normal and portable modes, and both apps passed the shared greedy and lazy WebKit cases.

- Two shared macOS WebKit cases verified the greedy inner capture and both captures of a lazy open-ended nullable repeat with a long variable-width group, on both minicards and card details.

## Spent time History

- Card History displays full-precision spent-time values using the same number formatting as History snapshots. All 147 shared macOS WebKit cases passed, covering undo and redo between fractional hours and zero, move reasons, retained activity, exact timestamps, and time reports and their exports across 143 locale cases.

## Template-list archive History

- The shared macOS WebKit regression verified that one undo or redo replays a template list and both of its cards, leaves another list’s card untouched, and records both archive transitions for each affected card.

## Scrum History reports and checkpoint recovery

- Four shared daily and sprint scope cases and all 45 checkpoint recovery cases passed on macOS WebKit. Daily Excel and PDF checks authenticate as the assigned-only board member. Checkpoint coverage includes rollback, conflict handling and member access in 15 locales.

## Keyboard and date History

- Four shared macOS WebKit tests verified that undo restores a cleared Received, Start, Due or End timestamp and redo clears it again. They also verified that undo removes a first assignment and redo restores its exact timestamp.

- Four shared macOS WebKit tests verified that card History undo and redo recover the exact Received, Start, Due and End timestamps.

- Shared macOS WebKit tests verified that undo restores the card overtime and due completion flags to true and redo restores them to false.

- Two shared macOS WebKit tests verified that requester and assigner History rows show the name added or removed, and that restoring a removal clears the selection and writes a restoration row.

- Two shared macOS WebKit tests verified that restoring a card assignee or label History row recovers the corresponding selection, including an empty selection, and records the restoration.

- Selecting a spent-time History row restores the exact fractional value or zero and records the restoration. All 17 shared History field cases passed in macOS WebKit.

- Four shared macOS WebKit cases verified that History restores the exact Received, Start, Due and End timestamps after they have been cleared and records each restoration.

- All 69 shared macOS WebKit cases passed, covering keyboard undo after list deletion, restoration of date-valued custom fields without changing text values, and retrying or forgetting unanswered History requests in 67 locales.

## Sandstorm backup recovery

- The macOS HTTP suite verified WAL recovery and avatar downloads from single-directory grain ZIPs. Both linked and CLI SQLite used files from the database directory and ignored same-named files at the archive root.

- Grain ZIPs may wrap the backup in one outer directory. The macOS HTTP suite verified attachment downloads, super-journal recovery, and refusal of archives with multiple candidate databases using linked and CLI SQLite.

- The macOS HTTP suite verified that a grain ZIP with `wekan.db` and `wekan.db-wal` exposes committed WAL data through linked and CLI SQLite, while a mismatched `wekan.sqlite-wal` is refused.

- The macOS HTTP suite verified recovery of grain ZIPs containing `wekan.db` and `wekan.db-journal` with linked and CLI SQLite. It also verified refusal when the backup instead pairs `wekan.db` with a `wekan.sqlite-journal` sidecar.

- Verified relocated grain backups on macOS with linked and CLI SQLite. The fixtures cover retained Unix and Windows journal paths, including a short-name rollback journal. Recovery uses the archived files and leaves the source files untouched.

- The read-only viewer recovers the WeKan database from grain ZIPs with a rollback journal and its matching, archived SQLite super-journal. The macOS HTTP suite passed with linked and CLI SQLite and verified that missing super-journals and entries for a same-named rollback journal in another directory are refused and source files stay unchanged.

## Read-only object downloads

- Verified attachment and avatar downloads against Azurite and fake-gcs-server on macOS, with linked and CLI SQLite and with FerretDB running and stopped. The fixtures verified that source objects and WeKan data files were unchanged.

- The WeKan data-folder viewer downloads attachments with nested object keys under the configured site prefix. Verified against a local S3 server on macOS with linked and CLI SQLite, both while FerretDB was running and after it stopped. The fixture verified that source objects and WeKan data files were unchanged.

## Card dependency History

- The shared macOS WebKit test verified dependency summaries, restoration of a changed dependency and its removal, and the History rows written by both restores.

## Custom field, voting and archive History

- Four shared macOS WebKit tests passed, covering custom field undo, redo and restore, vote and poker summaries without voter lists, and restoration of archived and unarchived card states. Custom field REST edits use the current card revision.

## Checklist and comment History

- Shared macOS WebKit coverage verifies undo and redo for copied checklists in both apps. The original stays in place, and redo restores the copied checklist’s visibility and item completion and assignment.

- Copying a checklist records the copy and its items in the destination card’s History, including checklist visibility, item completion, and assignee. Both focused macOS WebKit tests passed in both apps.

- Cross-board checklist History labels departures and arrivals separately using the existing translations. Both focused macOS WebKit tests passed in both apps.

- Cross-board checklist moves record departure and arrival in the respective boards, with each entry referring to its own card. Both focused macOS WebKit tests passed in both apps.

- Whole-checklist move entries show the source and destination card names. Both shared macOS WebKit move tests passed in both apps.

- Restore a whole checklist move between cards on the same board from the History page. The shared macOS WebKit test passed in both apps and confirmed that checklist items follow and a restore entry records both cards.

- Undo and redo whole checklist moves between cards on the same board. The shared macOS WebKit test passed in both apps and confirmed that the items follow the checklist.

- Moving a whole checklist to another card on the same board records the source and destination in History. The shared macOS WebKit test passed in both apps.

- Checklist item reorder entries show both the previous and new positions. The shared macOS WebKit test passed in both apps.

- Checklist item move entries show the source and destination checklist names. The shared macOS WebKit test passed in both apps.

- Restore a saved checklist item move from the History page. Restore preserves a newer item position and records both locations when it succeeds. The shared macOS WebKit test passed in both apps.

- Undo and redo moves between checklists from History. Replay checks access to both locations and preserves a newer position. The shared macOS WebKit tests passed in both apps.

- Moving an item between checklists records both locations and any affected positions in the destination. The shared macOS WebKit tests passed in both apps.

- Reordering items within a checklist records their previous and new positions in History. The shared macOS WebKit test passed in both apps for undoing and restoring the positions.

- Undo and redo checklist creation from History. Initial items undo before their checklist and redo after it. Shared macOS WebKit tests passed in both apps, including conflicts from a renamed checklist or an additional item.

- Undo and redo checklist item creation from History. Undo preserves an edited item, and redo restores the original item ID. The shared macOS WebKit tests passed in both apps.

- Creating a checklist or checklist item now records it in card History. The shared macOS WebKit regression passed in both apps for REST and rule creation, including checklists created with initial items.

- Rule-driven checklist completion and reopening record each changed item in History. The shared macOS WebKit regression passed in both apps for undo, restore, and unchanged items.

- All 10 shared macOS WebKit tests passed, including checklist visibility, titles and completion, comment restoration with original authorship, and comment undo and redo.

## List WIP History

- The shared History test verifies that undoing and redoing WIP enablement through board methods preserves the configured limit and soft flag. Both WIP History cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/16581db5412bc18c10fea81451253dd4ffe9ac71).

- The shared list History suite verifies that undo and redo of a REST WIP edit restore the limit value and both enabled and soft flags together. Both WIP History cases passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/6b756616ba1c107f8b46f27bee8ab6f8dc92f54d).

- Both shared macOS WebKit tests passed. They verify the previous and current list WIP limit, enabled and soft flags, and restoration after edits through REST and board methods. REST edits use the current list revision.

## Card people and label History

- All 10 shared macOS WebKit tests passed, including card label and member name display, changes to labels, members, assignees, requesters and assigners, and History undo, redo and restore. REST replacement tests now supply the current resource revision.

## Attachment History

- The shared Card History test verifies that redo preserves a newer cover and succeeds when retried after the conflict is cleared. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/18f623632d781ea8f4f7f36061edbe54e6aa56dc).

- The shared Card History test verifies that undoing a cover change preserves a newer cover and can be retried after the conflict is cleared. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/628ee88ad8ee84f6ba74e0a18f77e2ec4a5d2d48).

- The shared Card History test verifies that restoration skips a cover attachment belonging to another card and preserves the current cover. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/268bfe913877155acc2c22ed3a8fddc321ea29c6).

- HTML5 Card History shows filenames stored inside legacy attachment snapshots. The shared macOS WebKit spec verified the removal label and also passed the existing attachment restoration and byte checks.

## Checklist text layout

- HTML5 checklist text uses the available card width and wraps long words. The shipped stylesheet passed wide and narrow layout checks on macOS Chromium and WebKit. The shared macOS WebKit test opens a real card at desktop and mobile widths and checks that checklist paragraphs fill the item title and wrap long words without horizontal overflow.

## Card custom field editor

- The card custom field editor opens by field ID through the Popup API. A macOS WebKit check verified that renaming an imported Jira estimate preserves its estimate metadata.

## Jira worklogs

- Scoped Jira imports preserve manual worklogs and the remaining spent time when Dates is selected. People and Comments control imported worklog authors and notes.

- Board copies retain Jira estimate fields, assigned values and spent time. The board-level field editor, native import and invalid Jira time handling passed the full three-case shared Jira time spec on macOS WebKit.

- Jira imports retain manual worklogs in shared SQLite and keep any remaining spent time as a separate legacy entry. Import, export and reimport passed on macOS WebKit, along with the shared timing-selection regression.

- Jira exports include manual worklogs from shared SQLite when Dates is selected. People and Comments control authors and notes. A macOS WebKit HTTP check verified card scope, field selection and omission of worklogs whose sum exceeds the card’s spent time.

## Jira import field selection

- The shared Jira importBoard regression verifies that selecting Scrum creates a sprint and a release and links the issue, while excluding Scrum keeps the issue without those records. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/47679ab47823c3ca6febffdc09d1fa0cca4151f4).

- Two shared macOS WebKit tests verified independent Jira import selection for Description, Dates, People, Labels, Comments, Custom Fields, Checklists, Subtasks, and Dependencies.

- Jira imports retain the source issue key in the card title. Reimporting a WeKan Jira export preserves that title without adding the generated WEKAN key. The title round trip and two shared Jira regressions passed on macOS WebKit.

- Jira imports can select Dates and Custom Fields independently. The SQLite bridge now preserves an explicit empty custom field array on imported Jira cards. The unchanged shared WebKit regression verified that Dates retains spent time and Custom Fields retains estimates.

## Trello round trips

- Both shared Trello round-trip cases passed on macOS WebKit. JSON preserves checklists, comments, archived cards and numeric custom fields. ZIP preserves exact attachment bytes.

## Jira board transfers

- Jira imports retain referenced screen schemes and screens when their catalogs also contain unreferenced entries.

- Jira and native JSON transfers preserve issue type screen schemes, including default and issue type mappings, operation screens, tabs, and fields. The sidebar displays the imported scheme and screen details. The shared macOS WebKit round trip also verified omission of unreferenced screen definitions.

- Jira and native JSON transfers preserve field schemes, including allowed operations, issue type restrictions, field parameters, and per-issue-type overrides. The sidebar displays these details. The shared macOS WebKit round trip also verified that incomplete field lists are omitted while their scheme metadata is retained.

- Jira and native JSON transfers preserve the issue type catalog, project scope, and hierarchy. The sidebar displays hierarchy levels and resolves workflow and scheme mappings to issue type names when available. The shared macOS WebKit round trip passed in both apps.

- Jira and native JSON transfers preserve workflow and issue type scheme metadata, including default workflows, issue type mappings, and scheme membership. The sidebar displays the schemes and their mappings. The shared macOS WebKit round trip also verified omission of draft workflows and invalid scheme IDs.

- Jira project transfers retain the homepage, issue count, last issue update, priorities, and role metadata. The board sidebar exposes these details on empty projects. The shared macOS WebKit round trip also verified omission of credential-bearing URLs and invalid activity values.

- Empty Jira projects retain the project key, previous keys, lead display name, category, and status catalog through Jira and native JSON transfers. The board sidebar shows the project identity and category. The shared macOS WebKit round trip also verified field selection and removal of private source account details.

- Jira JSON exports write recognized issue component assignments to the Jira components field with their source IDs. Labels-only exports retain the board component catalog and unassigned component labels. The shared macOS WebKit regression passed in both apps.

- Whole-board Jira imports retain component labels and their metadata, including components that no issue uses. Card label tooltips show component descriptions. Jira exports omit account references, and native JSON reimport restores component metadata and explicitly mapped accounts.

- Scoped imports preserve Jira component metadata on new labels and reuse matching destination labels with their existing metadata. Scoped Jira export and reimport preserve the component details, with a people preview and explicit mapping to active destination board members.

- Scoped Jira imports restore closed sprint snapshots in an existing board and remap estimates and historical lists without changing the imported cards’ destination. Scrum-only export skips snapshots that need an excluded estimate field. The full shared macOS WebKit round trip passed.

- Closed Jira sprint imports use issue changelogs to recover past membership, status, and estimates at the sprint boundaries. A single-card Jira export carries the referenced sprint and only the exported card’s snapshot rows. The macOS WebKit import and reimport checks passed in both apps.

- Direct Jira imports can assign people to the importing user, create disabled placeholders, or map Jira identities to existing account IDs. A shared macOS WebKit test exercised all three modes.

- The Jira import form accepts a Scrum estimate field and unit. The shared macOS WebKit round trip verified that zero and fractional estimates survive Jira and native export and reimport, and board copy. Invalid estimates are rejected before creating a board.

- Closed Jira sprint imports preserve Data Lake estimates at sprint start and close, including zero and cleared values. The shared macOS WebKit round trip verified the snapshot rows and totals after export and reimport.

- Active Jira sprint imports combine Data Lake activation, membership, and status history with issue changelogs. The shared macOS WebKit round trip verified completion from board columns, saved commitment rows, and local sprint provenance.

- Jira imports reconstruct a partial start snapshot from issue changelogs at the recorded activation time. A macOS WebKit round trip verified that issues added after activation are excluded from the saved commitment.

- Portable Jira JSON preserves active sprints with saved start snapshots. A macOS WebKit round trip verified the activation time, card membership, and commitment estimates.

- Jira board exports assign local sprints a transfer ID without colliding with existing Jira IDs. A macOS WebKit round trip for planned sprints verified that the restored records retain their original Jira or WeKan provenance.

- Jira board transfers retain empty lists and archived cards referenced by sprint snapshots, including historical estimates and archive state. The shared macOS WebKit round trip also verified omission of unused declarations and unrelated archived cards.

- Jira board transfers preserve the historical status catalog and archived lists referenced by sprint snapshots. The shared macOS WebKit round trip verified that restored rows refer to local archived lists and retain completion.

- Jira sprint imports reconstruct archived lists from historical status names and issue-type-specific status IDs. A focused macOS WebKit import verified that snapshot rows point to the restored lists and retain completion.

- When Jira changelogs are unavailable, partial sprint snapshots use issues whose update timestamps precede the boundary and whose status is visible. The shared macOS WebKit regression verified snapshot membership and completion.

- Closed Jira sprint snapshots can use a Done category change date when resolution is unavailable. The shared macOS WebKit regression verified completion before and after the sprint boundary.

- Closed Jira sprints with assigned issues retain both planned and actual start dates. The macOS WebKit round trip also verified that the start snapshot uses the actual activation time.

- Unassigned closed Jira sprints keep partial snapshots at known start and completion boundaries. The shared macOS WebKit round trip also verified start-only, undated, and catalog-only sprints and stable catalog ordering.

- Undated closed Jira sprint catalog entries keep their name, goal, and source identity through export and reimport. A macOS WebKit round trip verified that their lifecycle dates and snapshots remain absent.

- Jira board transfers preserve explicitly catalog-only closed sprints, including separate planned and actual start dates and completion dates. A macOS WebKit round trip verified that their snapshots remain absent.

- Jira board transfers retain future sprints with no issue assignments. A macOS WebKit round trip verified duplicate source IDs and omission when Scrum is excluded.

- Preserve the source board name when importing Jira JSON. The shared macOS WebKit test verified the board name and omission of Scrum metadata when the import toggle is cleared.

- Jira board transfers retain unassigned releases, source provenance, and precise local release timestamps. The shared macOS WebKit test also verified omission when Scrum is excluded.

- Native Jira JSON uses its field schema to import single- and multi-select choices. The shared macOS WebKit test verified destination option IDs, repeat imports, and protection for fields shared across boards.

- Scoped imports of portable Jira JSON reuse destination dropdown IDs, add missing choices to board-local fields, and retain shared catalogs. A focused macOS WebKit test verified repeated imports and card assignments.

- Scoped Jira imports reuse matching destination labels, preserve explicit source colors, and reuse newly created label IDs on repeat imports.

- Verified on macOS WebKit that scoped Jira imports preserve the direction of blocking dependencies between imported cards, skip links to missing issues, and respect the Dependencies field selection.

- Import Jira API snapshots into an existing board scope. A macOS WebKit round trip verified card placement, comment replies and reactions, and local split completion.

- Jira JSON preserves comment replies and reactions through board reimport and imports into an existing board. The complete shared Jira and OpenProject field round trips passed on macOS WebKit, including empty-list export scope and local split completion.

- Jira JSON preserves board themes, custom theme colors, announcements, list policy and split-list settings, and per-person WIP limits. The macOS WebKit round trip also verified that the commitment list points to its restored local list.

- Jira board JSON preserves list categories, policy text, split settings, WIP limits, and list and swimlane colors. The shared macOS WebKit round trip verified these fields and the restored local split completion list.

- Jira board JSON preserves source status and priority independently of local list names. A focused macOS WebKit round trip also verified completion on cards without a due date.

- Jira board JSON preserves dropdown option order, unused options, and single- and multi-select assignments. A focused import, export and reimport check passed on macOS WebKit.

- Jira board JSON imports through the REST API. A focused macOS WebKit round trip verified ordered lists and swimlanes, including empty containers, and export scoped to an empty list.

## OpenProject REST import

- The OpenProject JSON import form lets users omit Scrum planning while keeping work packages. The shared regression verified that clearing Scrum settings skips sprints, versions and their card assignments. It passed in macOS WebKit on Weddy and WeLite. [Shared test](https://github.com/wekan/weddy/commit/ae421ec6045048abf696f6d79a459b7cd85084a4). [The shared importBoard regression](https://github.com/wekan/weddy/commit/51097a68617734106daf6391f4a382ffdb22d4ba) verifies both including and excluding Scrum through importFields on the same input. It passed in macOS WebKit on both apps.

- OpenProject JSON preserves local and linked dropdown options, list card-color inheritance, and comment threads and reactions in shared SQLite. The shared macOS WebKit round trip also verified that empty-list exports retain list settings and omit unused board labels.

- OpenProject board transfers preserve second-level effort, scheduling values, exact source timestamps, and workspace and category links. The shared macOS WebKit round trip also verified that a local list rename remains distinct from the original work-package status.

- OpenProject board imports respect field selection. The shared macOS WebKit test verified Description, Dates, Custom Fields, People, Subtasks and Labels individually, including source parent references when Subtasks is excluded.

- Board imports preserve public OpenProject journal changes as card comments. OpenProject exports reconstruct unchanged journal entries, and native backups preserve journal details while clearing old delivery IDs on restore. The shared macOS WebKit round trip also verified omission of internal activity and export of locally edited comments.

- Scoped OpenProject imports merge unselected list and version choices even when a snapshot has no cards. The shared macOS WebKit test verified repeated imports, same-name fields with different choice types, and card selections by source link.

- OpenProject board imports report unavailable sprint and version catalogs, and the Releases view shows locked status and visibility. The shared macOS WebKit test verified that unassigned planning records survive a board JSON round trip and are omitted when Scrum is excluded.

- OpenProject board JSON keeps same-name CustomOption and Version fields in separate catalogs. The shared macOS WebKit round trip verified selected and unselected options and their source links.

- Scoped OpenProject imports reuse matching scalar definitions and retain distinct fields with the same name and different types. The shared macOS WebKit case also verified exact source timestamp text when Dates is selected.

- Scoped OpenProject imports accept JSON and API snapshots and preserve undated completion when Dates is selected. The unchanged shared case passed in WeLite on macOS WebKit.

- OpenProject JSON preserves scalar schema types, explicitly cleared custom fields and midnight timestamps. The full shared cleared-scalar case passed on macOS WebKit.

- OpenProject JSON preserves cleared estimates, remaining time and progress. A focused import, export and reimport check also verified nonzero remaining duration on macOS WebKit.

- OpenProject JSON preserves the source parent path separately from the local parent link. Both shared parent and relation round-trip cases passed on macOS WebKit.

- OpenProject JSON round-trips scheduled and unscheduled milestones, completion and linked versions. The shared milestone and target-version case passed on macOS WebKit.

- The board import REST API accepts OpenProject JSON. The shared relation round-trip case verified relation types and direction on macOS WebKit.

## Scoped external exports

- Jira imports and exports preserve numeric votes and affected versions in their native JSON fields. Direct Jira imports return the board ID, and the shared round-trip case passed on macOS WebKit.

- Jira exports preserve public voters represented by imported board accounts and write imported numeric vote totals to Jira’s native votes field. A macOS WebKit HTTP check passed with and without People selected.

- Jira and OpenProject export active card watchers when People is selected. Jira also includes active members who voted publicly, with voter names omitted in anonymized exports. The shared regression passed on macOS WebKit.

- The card export popup opens through the WeKan Popup API with its card scope. The shared Jira, OpenProject, Deck and Kanboard scope regression passed on macOS WebKit.

- Kanboard JSON includes enabled hard WIP limits on selected lists, including empty lists. HTTP checks on macOS WebKit verified exports of an empty list with its limit and an empty swimlane.

- Mailbox and Evernote downloads are available for boards and scoped selections. Mailbox export uses a synthetic sender and includes card comments as replies. Evernote export includes descriptions, checklist items, comments, tags and reminders. All nine shared external-export cases passed on macOS WebKit.

- External text exports apply the requested card, list and swimlane scope before rendering and drop references to cards outside the export. Scoped export menus offer the supported external text and workbook formats. Eight shared cases passed on macOS WebKit, covering format selection, invalid scopes, outlines, task files, spreadsheets, issue exports and Taiga.

## Native HTTP verification

- The full HTML4 and HTML5 view suite passed on macOS with linked SQLite and the SQLite CLI backend. It covers member search, Azure DevOps CSV hierarchy, card moves, archive and restore, watcher notifications and attachment previews.

## Board member search

- Member search counts Unicode characters when matching prefixes and enforcing the minimum query length. The multibyte name prefix passed the native HTTP test on both linked and CLI SQLite.

- Board administrators can call the HTML5 searchUsers method to find enabled accounts by username, name or email. The shared case passed on macOS WebKit and Chromium and verifies that disabled accounts are filtered before the five-result limit.

## Card copy destination validation

- Card copy refuses deleted swimlanes in shared stores, and the HTML5 method returns the standard invalid-copy-destination error for invalid containers. Both shared browser cases passed on macOS WebKit and Chromium, including valid cross-board copies into board-wide lists.

## Attachment uploads

- Check the JPEG signature before decoding, so a generic attachment named .jpeg can still upload when its contents are not JPEG. The full admin HTTP suite passed on macOS, including generic uploads and valid Excel previews.

## Checklist REST list locks

- Refused checklist item collection updates record cross-board move attempts when the caller cannot write to the destination. Same-board reorder requests leave no cross-board audit event. The shared regression passed on macOS WebKit and Chromium.

- In shared stores, checklist and checklist-item REST writes honor list-level role refusals and record the blocked actor in the security event log. The shared regression passed on macOS WebKit and Chromium.

## OpenProject list limits

- Preserve fractional WIP limits in OpenProject transfer metadata across import, export and reimport. Values outside 1 through 9,007,199,254,740,991 are ignored, matching Weddy’s supported range.

## Admin HTTP tests

- Normalize the test database path before checking tenant-bound token hashes so the suite also passes when the temporary-directory path contains parent segments.

## OpenProject reminder dates

- Preserve reminder timestamps on import and export with Dates selected.
  HTTP tests with linked and CLI SQLite verify timezone normalization and
  reimport, including field selection when importing into an existing board.
  The CLI test also verifies omission on exports when Dates is excluded.

## OpenProject watcher exports

- Include each resolved card watcher once when People is selected. OpenProject
  HTTP tests pass with linked and CLI SQLite. The linked SQLite test also
  verifies that native exports retain each selected watcher's user record.
- Restore imported OpenProject watchers through the selected people mapping,
  retaining users who belong to the destination board. HTTP tests with
  linked and CLI SQLite verify reimport with the current-user mapping.
- Existing-board imports preserve destination-board watchers when People
  is selected. HTTP tests with linked and CLI SQLite verify deduplication
  and exclusion of users outside the destination board.

## OpenProject recurrence

- Include the card recurrence interval when Dates is selected for an
  OpenProject export. HTTP tests with linked and CLI SQLite verify that
  weekly recurrence survives import, export and reimport, unsupported
  yearly recurrence is ignored, and excluding Dates omits recurrence.

## OpenProject completion selection

- Preserve explicit true and false work package completion when Dates is
  selected and omit completion when Dates is excluded. Verified over HTTP
  with linked and CLI SQLite.

## OpenProject project title and description

- Include the board title in the project self link. Preserve the raw project
  description on import and include it on export when Description is selected.
  HTTP tests with linked and CLI SQLite verify the import and export behavior.

## OpenProject elapsed time

- Export positive elapsed hours to four decimal places in OpenProject work
  package durations. HTTP tests with linked and CLI SQLite verify that
  fractional seconds survive import, export, and reimport. Skip durations
  with repeated or out-of-order units and reject overflow before conversion. The
  linked and CLI SQLite HTTP fixtures verify out-of-order units and overflow.

## OpenProject parent links

- Mark parent links that use export-local work package IDs so importers can
  distinguish them from source OpenProject references. HTTP tests with
  linked and CLI SQLite verify that the parent resolves to the correct card
  after reimport.

## OpenProject relations and CLI view verification

- Preserve the direction of blocking, duplicate, and related work package
  links, folding reciprocal records and ignoring links outside the export.
  HTTP tests with linked and CLI SQLite verify duplicate-link direction
  after reimport.
- The full HTML4 and HTML5 HTTP view suite passed on macOS with CLI SQLite,
  including dropdown rollback, attachment previews and original downloads,
  import recovery, and watcher notifications. The suite also passed with
  linked SQLite.

## Blocked cards in existing-board imports

- Preserve blocked status and reason when importing cards into an existing board.

## Card placement in existing-board imports

- All eight shared scoped import and export browser cases passed against WeLite HTML5 on macOS WebKit and Chromium. They cover list and swimlane exports and JSON and ZIP placement beside a list, swimlane or card.

- Scoped imports use the title `List` for untitled lists, including when looking for an active list to reuse. Untitled swimlanes use `Swimlane`.

- Existing-board imports accept partial exports without a source board title. HTTP coverage verifies that imports with omitted or blank titles are rejected when submitted to create a board.

- Board- and swimlane-scoped imports reuse an active list with the same title and swimlane assignment, and place the imported cards in that list. HTTP coverage verifies that archived matches and matches in another swimlane are skipped. Reused lists are excluded from the scoped import response’s count of newly imported lists. The response includes any newly created fallback list or swimlane in its respective count.

- Scoped imports accept a destination card together with its list and swimlane. Conflicting destination IDs are rejected before any cards are written.

- Existing-board imports without a destination card append imported cards after the existing cards in each destination list and swimlane. Scoped imports order cards, lists and swimlanes by source sort values when Sort is selected and use file order otherwise. HTTP tests exercise both selections with conflicting file and sort order.

- HTTP tests verify that importing a list and its cards into a selected active swimlane places both in that swimlane.

- Scoped imports accept an existing board as the destination. Card-only imports reuse an active unassigned list or a list in the fallback swimlane when available. Board-only imports also reuse an active list in another active swimlane when the first swimlane has no compatible list. If no active list can be reused, the new default list belongs to the same swimlane as the imported cards and sorts after the existing lists. If all swimlanes are archived, a scoped import appends a fallback swimlane only when it has cards to place.

- HTTP tests verify that fallback card placement skips archived swimlanes. Explicitly selected archived swimlanes, lists and cards are refused before the import writes anything. The HTTP tests also cover soft-deleted cards and active cards in archived lists or swimlanes.

## WIP limits in existing-board imports

- HTTP tests verify that lists created by a scoped import preserve their width, collapsed state, WIP limit value, enabled state and soft-limit setting. These settings, including fractional WIP limits, survive a native export followed by a scoped reimport. Native imports use the default limit of 1 for values outside the supported numeric range. They also verify that Scrum categories follow the import field selection and that the native export includes preserved categories on archived lists unless Scrum is omitted from the export selection. An archived list with the same title stays archived when the import creates a new list. An active-only native export includes the new list and its cards and omits the archived match and its cards.

## Card links in existing-board imports

- Restore parent and dependency links between imported cards when selected. Skip self-dependencies and references to cards outside the import. Import unknown dependency types as Related to. HTTP tests verify that dependency colors and icons survive import. They also verify that legacy card-ID dependencies are restored as Related to links.

## Card members and assignees in existing-board imports

- Preserve card members, assignees, requesters, assigners and watchers who are active destination board members when People is selected.

## Card appearance in existing-board imports

- HTTP tests verify that card color, Story kind and split completion survive import into an existing board.

## Card completion in existing-board imports

- HTTP tests verify that card completion and date-only due dates follow the Dates selection on import.

## Checklist settings in existing-board imports

- HTTP tests verify that both checklist visibility settings survive import into an existing board. They also verify that items can derive their card from the checklist when the item omits its card ID.

## Checklist dates in existing-board imports

- Preserve checklist due and completion dates and checklist item due dates when Dates is selected, and omit them when Dates is excluded. Preserve assignees who are active destination board members when People is selected. HTTP coverage verifies that assignees outside the destination board are omitted.

## OpenProject checklist due dates

- Include checklist item due dates in OpenProject exports only when Dates is selected.

## Jira archived cards

- Preserve archived cards and restore their archive state through Jira JSON when exported with `archived=true`.
  The board export menu offers Jira export with archived items. The HTTP test follows the HTML5 menu link and verifies archive state after reimport.

## Jira export text format

- Mark exported Jira JSON as WeKan Markdown so compatible importers preserve original card titles and portable metadata.
  HTTP round-trip coverage verifies parent links that reference generated issue keys.

## Jira list placement

- The HTTP recovery test checks the circular Jira parent-link diagnostic and verifies both missing issue keys independently.

- Restore original board lists from WeKan Jira JSON exports when a list name differs from the Jira status.

## Jira label colors

- Preserve label colors across Jira JSON import and export.
  HTTP tests verify unused board labels and omission of the catalog when Labels is excluded.

## Jira checklists

- Preserve named and empty checklists across Jira JSON import and export.
  Export completed SQLite checklist items as Done in native Jira subtasks.
  Jira subtasks already imported as cards are omitted from the fallback checklist.
  Restore a parent link when exactly one imported Jira issue lists the child as a subtask and the child supplies no explicit parent or epic link.
  Handle numeric Jira issue IDs and retain explicit parent links when subtask lists disagree.
  An empty parent object allows fallback to the epic link or subtask list.
  Drop every link in a circular Jira parent chain while preserving links outside the cycle.
  The HTTP tests for checklist and parent-link transfers pass with both linked and CLI SQLite.
  Fall back to Jira subtasks when portable checklists are invalid.
  HTTP coverage verifies item due dates and assignees with Dates and People selected and checks their omission when those fields are excluded.

## Jira watchers

- Include card watchers when People is selected in Jira export and resolve Jira watchers through the existing import member mapping. Export each watcher once even if the stored card lists the same watcher repeatedly. HTTP coverage verifies that repeated Jira watcher identities mapped to the same board member also produce a single watcher on import.

## Jira card dates and recurrence

- Preserve start, received, end and reminder dates and supported recurrence across Jira JSON import and export.

## Jira due-date completion

- Preserve explicit due-date completion across Jira JSON import and export, even when it differs from Jira status.

## Jira swimlanes

- Preserve card swimlane assignments across Jira JSON import and export.

## Jira card colors

- Preserve card colors across Jira JSON import and export.

## Jira blocked status

- Preserve blocked status and reason across Jira JSON import and export.

## Jira card kinds and split completion

- Preserve Story and Task card kinds and the split completion marker across Jira JSON import and export.

## OpenProject backlog ranks

- Preserve original Scrum backlog ranks when OpenProject export renumbers work package positions.
  Import accepts source ranks without positions and respects explicit unranked markers.

## OpenProject split completion

- Preserve the completion marker for split cards across OpenProject import and export.

## OpenProject card kinds

- Preserve Story and Task card kinds on OpenProject import and export. The
  linked SQLite HTTP test verifies the Story round trip.

## OpenProject blocked status

- Include blocked status and reason in OpenProject exports. Export
  anonymization rewrites mentions in the reason. HTTP tests with linked
  and CLI SQLite verify blocked metadata, and the anonymization test verifies
  that mentions in the blocked reason are rewritten. HTTP tests on both
  SQLite backends also verify that blocked status and reason survive reimport.
  A blocked card without a reason retains its flag and exports no reason field.

## OpenProject target version labels

- Export target version labels when a card has no release assignments.
  HTTP tests with linked and CLI SQLite verify that reimport resolves the
  title to a release. Both backends verify that an explicit empty target list
  suppresses the legacy version link and leaves the card unassigned.

## OpenProject observed versions

- Round-trip observed-version links through card labels. Resolve links by
  ID using embedded version catalogs. HTTP tests with linked and CLI SQLite
  verify that a link resolved by ID survives export and reimport.

## OpenProject work package labels

- Export distinct OpenProject label names in the work package label collection.
  Import each native label once. HTTP tests with linked and CLI SQLite verify
  the round trip.

## OpenProject category links

- Export distinct category labels as work package category links. Include
  the legacy singular link when exactly one category is present. HTTP tests
  with linked and CLI SQLite verify native category import and reimport
  without duplicates.

## OpenProject project phase links

- Export an unambiguous project phase label as a work package phase link.
  Import the native link as a phase label. HTTP tests with linked and
  CLI SQLite verify native link import, export, and reimport. Native phase and
  priority links reuse matching portable card labels during import. The linked
  and CLI SQLite HTTP tests verify that reimport keeps one label per link.

## OpenProject priority links

- Expose a single distinct `priority:` label as the native work package
  priority link. Duplicate labels resolve to one priority and conflicting
  labels stay in the round-trip label list.

## CLI SQLite transaction rollback

- Write SQL statements on separate script lines so SQLite shell bail stops
  before a later COMMIT when a transaction guard fails. A regression test
  verifies that the preceding update rolls back. The CLI script test also
  compiles a multi-statement trigger containing a quoted semicolon. Read
  snapshot tests pass with linked and CLI SQLite.

## Portable Float Map attachment previews

- Recognize grayscale and RGB PFM attachments and render bounded PNG
  previews. Verify endianness, scaling, bottom-up rows, and rejection of
  truncated raster data and non-finite samples. HTTP tests pass with linked
  and CLI SQLite for thumbnails, Excel previews, and byte-for-byte original
  downloads.

## Wider String Template repeats

- Global captured alternatives support variable-width branches that match
  independently of preceding text. Tests verify capture numbering and
  before-match and after-match replacement tokens across successive matches.
  Shared Chromium coverage verifies capture numbering and before-match
  substitutions in both card views. Nested groups enclosing the whole
  alternative preserve both named and numbered captures. A noncapturing
  wrapper also preserves the named and numbered captures inside each branch.
  Unanchored alternatives can combine an enclosing capture with named and
  numbered captures that belong to individual branches. Surrounding line
  anchors also preserve both kinds of capture. Literal prefixes and suffixes
  around noncapturing wrappers preserve branch-local captures. Literal text
  outside a capturing wrapper also stays outside the enclosing capture,
  while branch-local names and numbers are retained. Shared Chromium
  coverage verifies the capture boundaries in both card views. Nested enclosing
  captures keep distinct spans when a literal belongs to only one group. The
  shared Chromium test verifies those distinct spans in both card views.
  Line anchors around the wrapper apply to every branch. Shared Chromium
  coverage verifies the branch-local captures in both card views. Shared Chromium
  coverage verifies both kinds of capture in minicards and card details. The portable matcher also evaluates word
  boundaries against the original text at each successive search offset. The same
  search verifies global multiline alternatives that consume LF and CRLF,
  with both cross-line and single-line captures in one replacement. Chromium
  verifies their rendered order in both card views.
  Shared Chromium coverage verifies those boundaries in both card views. Regression
  coverage includes successive `\G` matches and empty matches in CRLF mode.

- Shared Chromium tests verify named captures from wide fixed-width and
  nullable repeats on minicards and in card details.

- Accept repeat counts above 1,000 in the portable matcher, including
  the named capture in a repeated 1,200-character literal block. Verify
  1,200 iterations of a short literal block in both regex engines. Verify lazy
  bounded and open ranges with the same block. Verify named captures at
  the 10,000-character subject limit. Verify a nullable range with a 10,000
  iteration maximum and an inner named capture. Verify both wide repeat cases
  in native card and minicard HTML. Verify a lazy optional inner group with a lazy
  outer range and a required suffix. Verify a standalone named capture with
  a 10,000-character exact literal repeat. Verify standalone lazy bounded
  and open ranges with minimum counts above 1,000. Verify nested and standalone
  wide repeats of escaped punctuation. Verify wide repeats of digit classes
  and the digit shorthand. Verify a wide repeated class mixing a shorthand,
  a literal range and an escaped closing bracket. Verify wide Unicode property
  repeats with a supplementary character in the final capture. Verify wide repeats
  of hexadecimal Unicode escapes inside and outside character classes. Verify
  zero-padded Unicode escapes with wide repeats. Accept three-digit octal
  escapes in the portable matcher and verify wide repeats. Verify a wide
  repeat with a POSIX digit class and a named final capture. Verify wide wildcard
  repeats across a newline with and without dot-all mode. Verify a wide repeat
  with escaped newline and tab characters. Verify a wide lazy escaped
  literal repeat between a text prefix and suffix. Verify a nested fixed repeat
  between the same delimiters. Verify a nested fixed repeat between Unicode
  text delimiters. Verify its capture in card and minicard HTML. Verify two
  wide repeats with distinct named captures in one pattern. Verify a wide
  nested repeat alongside a standalone repeat. Verify numbered captures before
  and after a wide repeat. Verify a named escaped delimiter after a wide repeat. Preserve numbered captures across wide, fully anchored
  alternatives with the portable matcher as well as PCRE2. Noncapturing
  groups inside branches preserve the numbered capture positions. Escaped pipes
  and pipes in simple character classes stay within their branch. Invalid later
  branches reject the pattern even if an earlier branch matches. An escaped
  dollar remains literal when checking branch anchors. Accept absolute start
  and end anchors in wide captured alternatives. Preserve named captures
  across branches and substitute empty text for names absent from the match.
  Validate later branches without expanding their unused replacement text.
  Support alternatives anchored only at the start and preserve trailing text.
  For a single unanchored replacement, choose the earliest matching branch.
  Verify that branch order breaks ties between overlapping matches.
  Expand only its replacement so other matches cannot exhaust the output limit.
  Apply the same earliest-match rule to alternatives with multiline anchors.
  Replace matching lines globally for fully anchored alternatives whose
  branches cannot span lines. Preserve carriage returns in CRLF input under
  the default LF anchor rules. Before-match and after-match replacement tokens
  use the full input, subject to the replacement size limit. Skip expansion
  on unmatched lines so they cannot exhaust that limit.
  Support global replacements across wide literal alternatives. Preserve numbered
  and named captures for each matching branch, including unanchored patterns.
  Verify two-digit replacement references and trailing literal digits.
  Preserve escaped pipes inside captures across global literal alternatives.
  Verify empty captured branches at character boundaries in global replacements.
  Support zero-count atoms inside captured literal alternatives. Accept bare
  empty branches while preserving capture numbering and branch priority. Verify
  that empty matches advance over whole UTF-8 characters. Preserve quoted
  pipes and parentheses inside captures in global literal alternatives.
  Support fixed repeats of escaped literals in those alternatives, including
  zero-count escapes and multibyte capture offsets. Fixed repeats also accept
  raw UTF-8 literals, with coverage for BMP and supplementary characters.
  Verify multiline branches containing literal line breaks and accept fixed
  repeats of unescaped punctuation and line breaks in captured alternatives.
  Use the fixed-literal matcher for named captures in sequences, including
  wide escaped repeats and repeated UTF-8 literals.
  Support fixed repeats on the last character of a quoted literal in
  captured alternatives, including zero repeats and UTF-8 characters. Empty quoted
  segments preserve the preceding atom when a fixed repeat follows. Fixed
  counts in captured alternatives also accept the lazy suffix. Equal-bound
  ranges such as `{2,2}` use the same fixed-count match. Grouped literal
  alternatives with surrounding text also accept wide fixed repeats. Nested
  groups retain both their capture names and numbers. Equal bounds and lazy
  suffixes are accepted in these grouped fixed repeats. Shared Chromium
  coverage verifies a 1,300-character named capture in both card views. Captured literal
  branches also preserve leading and trailing word-boundary assertions. With
  `(*UCP)`, those assertions use Unicode word categories on both sides. A pipe
  used as a control-escape operand stays inside its literal branch. Literal
  branches also accept Unicode code point escapes, including exact repeats.
  Caseless literal branches match Kelvin sign and long s and retain original
  UTF-8 bytes in replacements and captures. Shared Chromium coverage checks
  the rendered result in minicards and card details.
  Captured alternatives accept variable-width shorthand atoms in first-match
  replacement and in global line-anchored replacement when the atoms cannot
  consume line breaks. The same line-anchored replacement handles bracket
  classes that exclude LF, escaped punctuation and dot without dot-all. This
  includes negated classes and classes beginning with a literal `]`. Shared
  Chromium coverage checks multiline bracket alternatives in both card views.
  POSIX bracket members also work in line-anchored captured alternatives.
  Line-start alternatives can match a prefix and preserve the rest of the
  line in both the output and the after-match replacement token. Consuming
  line-end alternatives preserve the line prefix in before-match tokens. They
  also accept greedy and lazy repeats with a positive lower bound. Shared
  Chromium coverage verifies lazy line-end captures in both card views. It also
  checks that line-prefix captures leave unmatched suffixes visible. The
  line matcher accepts numeric escapes that decode to characters other than LF.
  Control escapes are classified by their decoded character as well. A
  control escape for LF can match across lines in first-match replacement.
  Quoted pipes and parentheses stay literal beside variable-width atoms in
  line-anchored captured alternatives. Horizontal whitespace and non-vertical
  whitespace are eligible for line splitting. First-match alternatives also
  accept newline escapes such as `\R`. Bracket classes with whitespace
  properties can use line splitting when the complete class excludes LF. The
  same check applies to standalone Unicode property escapes. Explicit
  `(*LF)` keeps carriage returns within lines during global replacement. Explicit
  `(*CR)` splits on carriage returns and keeps line feeds inside captures.
  `(*CRLF)` keeps each two-byte separator intact during replacement. Shared
  Chromium coverage also verifies captures from CRLF input with optional
  carriage returns in the pattern and default LF mode.
  `(*ANYCRLF)` preserves mixed CR, LF and CRLF separators. The same matcher
  handles `(*ANY)` and preserves Unicode line separators and NEL. Bracket
  classes and Unicode properties can use that mode when they exclude every
  recognized newline. The line matcher also honors `(*NUL)` and preserves
  the NUL separators. First-match alternatives preserve the selected
  `(*BSR_ANYCRLF)` or `(*BSR_UNICODE)` interpretation of `\R`. The
  line matcher preserves `(*UCP)` across branches, including when combined
  with `(*LF)` in either order. It recognizes Unicode
  digits and letters in captured alternatives. Chromium also verifies
  multiline Unicode letter captures in minicards and card details. Variable-width
  line alternatives retain word-boundary assertions in ASCII and UCP modes.
  First-match alternatives support `\Z`, including a match before the final LF.
  They also recognize `\G` at the initial search position. Global
  line-end alternatives can replace zero-width matches when every branch
  is zero-width, including at the end of an empty line. A consuming suffix
  can also be followed by a zero-width branch on the same line. The same
  branch can supply both matches when its suffix is nullable. Shared Chromium
  coverage verifies the second capture in minicards and card details. Without
  multiline mode, suffix alternatives use the full input and match only at
  its end, including when a branch consumes a line break. Shared Chromium
  coverage verifies the capture in minicards and card details. A leading `\A`
  keeps its branch on the first line when mixed with line-start branches. A
  trailing `\z` keeps its branch on the final line when mixed with line-end
  branches. Capture numbering stays consistent across lines. A trailing
  `\Z` can also match immediately before the final LF. Shared Chromium
  coverage checks absolute-end and ordinary line-end captures in both card views.

## Closed sprint history in Jira imports

- Retain dated closed sprints and their card assignments on Jira reimport. Sprint
  dates can come from a later issue that references the same sprint. Accept
  Jira timestamps with compact timezone offsets in sprint dates and histories.
  Use the planned end when Jira supplies no usable completion timestamp.
  Replay Jira sprint membership and known status changes for the partial
  start and close snapshots. Use the issue resolution date when the historical
  status category is unavailable. Include configured Jira estimates in snapshot
  rows and totals, and count missing estimates separately. Retain the estimate
  unit and the imported field reference in each snapshot. Include the default
  working days so sprint reports can calculate their schedule. Label partial
  snapshots in sprint and velocity report downloads.

## Actual sprint start dates in Jira exports

- Use the actual start timestamp for closed sprints when available, matching
  Weddy. Keep the planned start as the fallback.
- Include each closed past sprint once, followed by the current assignment.

## Cancelled Scrum planning in external exports

- Exclude cancelled sprints from external planning downloads and omit their
  card assignments. Exclude cancelled releases from GitLab, Linear and
  OpenProject while preserving Jira's release export behavior.

## Pivotal Tracker export of OpenProject sprint dates

- Native HTTP coverage verifies that a sprint imported from OpenProject
  appears as a numbered Pivotal Tracker iteration with its original dates.
- Omit cancelled sprints from Pivotal Tracker CSV and number the remaining
  iterations consecutively, matching Weddy.

## GitLab and Linear export of OpenProject planning assignments

- Native HTTP coverage verifies that a sprint and primary release imported
  from OpenProject appear as a GitLab iteration and milestone and a Linear
  cycle and project milestone.

## OpenProject card labels

- Preserve ordinary card label names and colors through HTTP import, export
  and reimport.
- Keep board label definitions and colors even when no card uses them.

## OpenProject card checklists

- Preserve checklist titles, item order, completion, and deadlines through HTTP import,
  export and reimport.
- Map checklist item assignees through the import’s member selection and
  include assignee names when people are selected for export.
- Verify that empty checklists retain their title and position through the
  HTTP round trip.

## OpenProject card received timestamps

- Preserve the card received timestamp through HTTP import, export and reimport.

## OpenProject board lists

- Preserve empty lists and board list order through HTTP import, export and
  reimport. A work package can name its WeKan list separately from its status.
- Preserve list colors, including those on empty lists, in the same round trip.
- Preserve work-in-progress limit values and their enabled and soft flags.

## OpenProject card swimlanes

- Preserve card swimlane names through HTTP import, export and reimport.
- Retain empty swimlanes, their colors, and board swimlane order through the
  same HTTP round trip.

## OpenProject card colors

- Preserve card colors through HTTP import, export and reimport.

## OpenProject card completion

- Preserve card end dates and due completion through HTTP import, export
  and reimport.

## OpenProject card update timestamps

- Preserve the original offset in OpenProject `updatedAt` exports and store the equivalent UTC card modification time on import and reimport. The macOS HTTP regression also checks Jira's planned start and actual activation dates for a closed sprint. [Regression](https://github.com/wekan/welite/commit/95f292a8a72d4080e18f92f1df5c00c4a55378e4).

## OpenProject target versions

- OpenProject board exports and reimports retain standalone planning records
  even when no card has an assignment. The HTTP regression covers versions
  and planned sprints, including their start and end dates, and verifies
  that completed sprints without snapshots
  are skipped.

- Preserve locked version status and sharing through HTTP import, export,
  and reimport.

- Work packages export all mapped release assignments in order and preserve
  the primary version link. Duplicate and unavailable releases are skipped.
- Import preserves the ordered target version list, including an explicit
  empty list, and accepts legacy single-version links. Verified by native
  HTTP import, export, and reimport.
- Version records embedded in individual work packages also supply the
  release names and metadata for target-version links.
- Title-only planning links use the metadata of a uniquely named resource.
  A unique match embedded in the work package takes precedence over
  other resources with the same name elsewhere in the export.

## Native History verification with conditional writes

- The native admin HTTP suite sends current revisions for card, list,
  swimlane and custom-field edits before testing History. The full suite
  passes with linked and CLI SQLite on macOS, including undo, redo and
  selected restore.

## Revision-aware card relation checks

- Native card edit tests send current revisions when checking label, member
  and assignee validation. Invalid relations leave the card unchanged, and
  a failed label write rolls back the full edit.

## Native custom-field write verification

- HTTP fixtures attach fields before editing values and send the current
  card revision. Coverage includes rollback after a failed update and
  HTTP 409 for an unattached field, with no change to stored values.

## Revision-aware native REST checks

- The linked SQLite view suite passed with revision-aware board renames and
  card moves. It checks missing and stale rename revisions and keeps the
  cross-board move refusals covered.

- Card archive-only and list edit checks use current resource revisions.
  This covers repeat archive requests, list validation, and WIP permissions
  through the conditional write routes.

## REST list and swimlane move scope checks

- The native HTTP suite verifies that move handlers check both board scopes
  and reject lists and swimlanes outside the source board without writes.

## Localized HTML5 administrator error pages

- Security, Features, and Recovery return a localized 404 title and
  heading for ordinary members. HTTP checks verify Arabic and Finnish
  text, language headers, and the document direction.
- The native admin HTTP suite sends the current board revision for rename
  and rollback checks, reaching the transactional mutation in both cases.

## Bounded REST card field history reads

- Read candidate rows in batches of 128 from a single SQLite snapshot.
  Apply the requested offset after excluding unchanged values and
  cross-board position rows. The shared regression passes with linked
  and CLI SQLite.
- Resume each batch from the previous batch’s final timestamp and row ID.
  This keeps the intermediate sort bounded as the request advances.

## REST attachment cleanup with CLI SQLite

- The shared single and bulk card deletion tests pass with CLI SQLite on
  macOS. They verify that denied requests leave attachments intact, deletion
  records activity and history, and recovery downloads return the original
  bytes. Previously deleted and sibling attachments retain their metadata.

## REST organization and team feature flags

- Six shared WeKan REST cases verify per-record updates, empty updates,
  missing records, and administrator access for organizations and teams.

## REST board ownership transfer

- An administrator taking ownership from their own account receives an empty
  list and keeps their board memberships. The shared REST specs also verify
  that ordinary users cannot transfer ownership. Both tests pass with linked
  and CLI SQLite.

## Conditional REST bulk card updates

- Bulk edits check each card’s revision independently and merge supplied
  custom-field values with the card’s existing values. Bulk edits accept
  title, description, and date fields and record edit activity and REST
  custom-field History.

## Conditional REST card custom-field writes

- The dedicated custom-field endpoint requires the current card ETag.
  SQLite checks the revision before saving the field value.

## Portable String Template capture allocation

- Portable repeat expansion checks the total number of capture records
  before copying iteration histories. Over-budget patterns preserve the
  original template token. Width calculations use 64-bit arithmetic
  before checking the expansion budget. Regression cases cover maximum
  repeat counts when a consuming iteration cannot fit before the suffix.

## Nullable String Template repeat coverage

- The built-in matcher accepts nested noncapturing alternatives of two ASCII letters. Shared macOS WebKit coverage checks the last named capture in a lazy repeat that matches each alternative in succession. [Shared test](https://github.com/wekan/weddy/commit/269f788f6c690ac017e23aa5c43bc24a55649b7c).

- Shared macOS WebKit tests verify that minicards and card details render named captures for lazy repeats of nested optional groups, including mixed CRLF and LF, and preserve the input when a required suffix is absent. [Shared tests](https://github.com/wekan/weddy/commit/d174255611fa9a3ee9b95bbb198842375a14edbf).

- Verify that lazy repeats of optional named groups preserve both captures across mixed CRLF and LF line endings with and without PCRE2.

- The built-in matcher measures consuming widths through nested optional groups when bounding lazy repeats. Tests cover a named capture, optional runs of different widths, case-insensitive matching, and an unchanged subject when the suffix fails.

- Greedy and lazy finite and open-ended repeats of optional fixed-width
  literals work with and without PCRE2. The portable engine bounds
  expansion by the subject length and its existing memory budget for both
  finite and open-ended counts. Finite ranges can also repeat a lazy optional
  sequence while preserving the capture required by a trailing anchor.
  Finite and open-ended repeats preserve the final capture of an optional
  fixed-width literal, including a greedy empty final iteration. Optional inner
  captures retain the last value they matched. The portable engine also
  handles an optional atom with a finite range of consuming widths. Optional
  sequences use the minimum width of their required consuming atoms. The tests
  verify greedy and lazy optional alternatives with different widths in PCRE2
  and preservation of the unchanged template token in portable mode.

## Nested exact String Template repeats

- Regression coverage verifies a 2,000-character nested exact literal
  repeat and a one-character-short subject, with and without PCRE2. The tests
  also verify the final iteration for numbered and named captures. Greedy, lazy, and
  zero-minimum finite ranges over exact literals are also covered. Regression
  tests also cover line and absolute anchors around these repeats. Greedy and lazy
  open-ended repeats over exact literals preserve the final capture. Tests
  also verify exact outer counts over consuming variable-width groups. Tests
  also cover greedy and lazy bounded non-capturing ranges over these groups.
  Bounded ranges also preserve the final numbered or named capture. Tests
  verify that skipping a group leaves its capture unset. The tests also
  cover a lazy open-ended repeat over a consuming variable-width group. Coverage
  also verifies the final capture after 64 required iterations. Tests cover
  retention of optional nested captures across exact repeats. Greedy and lazy
  finite ranges over those groups are also covered. The tests verify an
  optional nested capture in a greedy open-ended repeat as well.

## Atomic cross-board REST card moves

- Cross-board moves check the card revision and commit accompanying
  field edits in the same SQLite transaction as the move.

## Atomic same-board REST card moves

- A card’s same-board move and accompanying field edits commit in one
  SQLite transaction. A rejected destination leaves the card unchanged.

## Conditional REST card field updates

- Card field updates require a current If-Match header. SQLite checks the
  revision in the same transaction that writes the fields, and stale
  requests return HTTP 412.

## REST card read revisions

- Direct and list-scoped card reads return the same revision and ETag
  from the SQLite snapshot used to read the card.

## Board label deletion History replay

- Undo and restore reinsert a REST-deleted board label in its original
  position and restore its card assignments. Redo removes it again.
  SQLite commits the replay and its History entry together. The History page
  displays the label, author, and source.

## Conditional REST board label deletion

- Board admins can delete a label using the current board ETag. The
  deletion removes its assignments on that board and records a history
  row in the same SQLite transaction. The row records the REST source and
  its checksum verifies against WeKan’s history integrity checker.

## Consistent REST resource revisions

- Board, list and swimlane reads take the response body and its ETag
  from the same SQLite snapshot.

## REST revisions for board view widths

- Board view width reads and writes return a board ETag. The update
  requires If-Match, and competing writes using the same ETag are
  rejected with HTTP 412 once one has succeeded.

## REST revisions for boards, lists and swimlanes

- Resource reads expose an ETag and revision. Edits require a current
  If-Match header, and stale writes return HTTP 412. The shared REST
  regression passed with the linked and command-line SQLite backends.

## REST list swimlane binding and sharing

- Create a list in the default or a selected swimlane, or explicitly
  share it across swimlanes. Binding an existing list moves its cards.

## REST card deletion scope regression coverage

- The shared HTTP case verifies that deleting through the wrong list
  leaves the card and checklist intact.

## REST missing-resource regression coverage

- Shared HTTP tests cover missing dependencies, domains, custom fields,
  dropdown items, and token deletion for unknown users.

## REST board membership regression coverage

- The shared case checks missing users, missing memberships, and refusal
  to remove the last board administrator on both SQLite backends.

## REST board domain reads

- The board response includes domains for active members and site
  administrators. The dedicated listing remains site-admin only.

## REST board domain writes

- Initialize missing or null domain lists in older board documents when
  adding the first domain. Shared tests cover normalized names and
  repeated deletion.

## REST list and swimlane deletion responses

- Missing, foreign, and already-deleted containers return JSON 404.
  The shared REST regression passed with linked and CLI SQLite.

## REST card archive regression coverage

- Shared HTTP tests cover missing and out-of-scope cards and requests
  repeated after a card reaches the requested state.

## REST card attachment deletion regression coverage

- Shared HTTP tests cover attachment history and retained downloads after
  single and bulk card deletion, including preservation of sibling files.

## REST custom-field definition regression coverage

- Shared HTTP tests cover authorization, board scope, and deleting a
  field's card values while preserving other fields.

## REST dropdown option regression coverage

- Shared HTTP tests cover renames, deletions, protected fields, and
  URL-encoded option IDs.

## REST card title and sort regression coverage

- Shared HTTP tests cover clearing a title, setting sort to zero, and
  rejecting invalid or out-of-scope edits.

## REST card membership and assignment scope

- Archived cards return the same not-found response as other out-of-scope
  cards. The shared HTTP checks cover stale assignments and repeat removals
  on linked and CLI SQLite.

## REST list moves

- Move lists through REST. Cross-board moves place cards in the destination
  swimlane and reuse a visible matching list when available. Explicit
  positions count visible lists only.

## REST swimlane moves

- Move and reorder swimlanes through REST. Cross-board moves replace the
  last active source lane and preserve archived and legacy lanes.

## REST comment threads and board comment sync

- Replies attach to the root comment. Board comment sync includes comments
  created or edited since the requested timestamp and follows card ownership.

## Swimlane validation in REST bulk card creation

- Cards inherit the request swimlane when needed. A missing or invalid
  swimlane produces an indexed error and the batch continues.

## REST edits to unattached custom fields

- Saving an unattached custom field returns HTTP 409 and leaves the card
  unchanged. The shared regression passed with linked and CLI SQLite.

## REST board member directory

- The board member directory returns names and roles and omits email
  addresses. The shared regression passed with linked and CLI SQLite.

## Board-wide REST card sync and deltas

- Get the board card list or changes since an ISO timestamp. The shared
  WeKan regression passed with linked and CLI SQLite and covers conditional
  reads, archives, deletions, cross-board moves, and restores.

## Conditional REST collection reads

- Board lists and list and swimlane card responses return ETags and honor
  matching validators after checking board access.

## Sync fields in REST card lists

- List and swimlane results include timestamps, labels, members and
  custom fields. The shared HTTP regression passed on linked and CLI SQLite
  and confirms admin-only values remain concealed from regular members.

## Related counts in REST card lists

- List and swimlane responses include comment counts, latest comment time,
  checklist totals and completion, and live attachment counts. The shared
  HTTP regression passed on linked and CLI SQLite, including counts after
  creation and deletion.

## REST attachment lists

- Resolve imported attachments by their card location and include legacy
  CollectionFS records in card-scoped results. Both shared WebKit tests
  passed on macOS with linked and CLI SQLite, including missing and
  mismatched locations.

## Live board date settings

- Read both date-display settings from one shared settings snapshot during
  live polling. The global, board and member date settings test passed in
  macOS WebKit with linked SQLite.

## Shared browser runner on CLI SQLite

- Select the CLI backend with `WELITE_WKUI_BACKEND=cli`. The runner checks
  SQLite extension support, builds the extension and server, and launches
  the browser against a fresh shared FerretDB store.

## Shared HTML5 forecast on CLI SQLite

- Order forecast blockers by target card ID so the query works with
  the shared dependency view. The macOS CLI SQLite browser run now
  opens the seeded board and reaches the REST list-width update.

## REST list width settings

- Read and update board-wide default and automatic list widths. The shared
  macOS WebKit test verifies rendered widths, validation and admin access.
  A custom list width survives default changes, and invalid combined
  updates preserve automatic sizing. The full case also passed in macOS
  WebKit with CLI SQLite. The CLI runner allows more time for requests
  and live redraws, and the case took about three minutes on this host.

## REST overtime coverage

- Fresh card requests in macOS WebKit with CLI SQLite showed the expected
  badge color after enabling and disabling overtime through JSON and form
  updates. Live board refreshes bypass cached fragments and detect changes
  to spent time and overtime. The open-card case passed without retries
  on CLI SQLite in about eight minutes. After the live refresh change,
  both overtime cases and the list-width case also passed with linked
  SQLite in macOS WebKit.

- Both shared cases passed in macOS WebKit, covering JSON and form edits,
  badge updates and rejected writes.

## REST bulk card creation

- Reject non-string parent IDs per entry and continue processing the batch.
  All six shared card-parent cases passed in macOS WebKit on WeLite with
  linked and CLI SQLite.

## Avatar and password submit browser coverage

- Shared macOS WebKit tests verify that stored avatar URLs follow the
  active base path and lazy scripts load from the page origin. Two
  browser fixtures also verify the shared password submit handler
  receives one submission after either a click or Enter.

## Minicard and Rule browser coverage

- Six shared tests passed in macOS WebKit on Weddy and WeLite. They
  cover compact minicard layout with the caret and menu shown or hidden,
  drag handle placement, Admin Panel updates on open boards, and a rule
  that colors a card when it moves to a later list.

## Card dependency REST coverage

- Both dependency REST tests also passed in macOS WebKit with CLI SQLite.
  The CLI run verified CRUD, input validation and authentication.

- Both shared card dependency REST tests passed in macOS WebKit on
  WeLite and Weddy. They verify create, read, update and delete with
  type, color and icon, invalid input handling, and rejection of
  unauthenticated requests.

## Board Excel export coverage

- Board document downloads send an extended UTF-8 filename alongside the existing filename. All five Excel export cases passed against WeLite on macOS WebKit.

- All four shared board Excel export cases passed in macOS WebKit on
  both apps. They verify the board-menu download, both public workbook
  layouts, access checks for private boards, and HTTP 404 for missing
  or deleted boards.

## Card drag and archive browser coverage

- Nine card drag and layout cases and the archived subtask helper board
  case passed in macOS WebKit on both apps. The drag cases cover list
  scrolling, cross-list drops, reordering and repeated list collapse.
  The fast touch-drag test requires Chromium CDP and was skipped.

## Board filter browser coverage

- Four shared board filter cases passed in macOS WebKit on both apps.
  They verify keyboard selection for people and labels, date validation
  and clearing for historical card moves, and local midnight boundaries
  across daylight saving changes.

## Search browser coverage

- All ten shared board and global search cases passed in macOS WebKit
  on both apps. They cover query matching, board access, Enter navigation
  through board results, and localized search in Latin, Veps and Corsican.

## Activity and notification browser coverage

- All 12 shared activity and notification cases passed in macOS WebKit
  on both apps. They cover card and board activity, working-time fields,
  mention selection and delivery, muted boards and explicit list watching,
  and preserving Markdown and emoji when editing comments.

## Attachment and link browser coverage

- Seven shared attachment and link cases passed in macOS WebKit on
  both apps. They cover attachment controls and existing files, native
  PDF and isolated Office previews, clickable description links, image
  paste handler setup, and copying a card link.

## Label and due-date browser coverage

- All ten shared label and due-date cases passed in macOS WebKit on
  Weddy and WeLite. They verify label creation and assignment, opening
  and editing dated cards, saving today by default, replacing and
  clearing due dates, and reopening the start-date editor.

## Card operations browser coverage

- All 19 card operations cases selected by the shared manifests passed
  in macOS WebKit on Weddy and WeLite. They cover archive and restore,
  moves and copies, card placement and sorting, custom field controls,
  bulk edits, linked-card snapshots, and the attachment viewer.

## Advanced date filter browser coverage

- Both shared advanced date filter cases passed in macOS WebKit on Weddy
  and WeLite. They verify native date conditions combined with custom
  fields and rule matching, and a bounded card modification date query.

## Scrum copy browser coverage

- Five shared Scrum board-copy and move cases passed in macOS WebKit on
  both apps. They verify remapping or omitting Scrum planning during
  board duplication and preserving the correct list category when a
  cross-board list or swimlane move creates or reuses a list.

- Both Scrum copy cases passed in macOS WebKit on Weddy and WeLite.
  They verify board boundaries for card and subtask copies and preserve
  Scrum categories and planning scope when copying lists and swimlanes.

## String Template browser coverage

- All 82 shared String Template regex and linked-card cases selected by
  `tests/wkui/specs.txt` passed in macOS WebKit on WeLite's HTML5 view.
  The cases cover replacement tokens, Unicode, repetition and anchors,
  and refresh of linked-card context and access in minicards and card details.

## Server shutdown

- The HTTP/1.1 connection suite passed on Apple Silicon macOS with linked
  and CLI SQLite. It verified advertised connection closure, actual EOF,
  and successful pooled GET and POST reconnections without resets.

- Apple Silicon macOS passed SIGTERM and SIGINT shutdown checks on linked
  and CLI SQLite with idle, busy, and partially received connections.
  Both backends exited cleanly, restarted immediately, and passed SQLite integrity checks.

## Portable entropy

- Verified native and portable entropy on Apple Silicon macOS with linked
  and CLI SQLite. The suite passed concurrent single-use stock consumption
  and refusal when the stock was unavailable or invalid.

## Strict SQLite filenames

- Apple Silicon macOS passed the linked and CLI short-filename and shared
  FerretDB HTTP suites with SQLite 3.54.1. The tests verified live short
  sidecars, restart persistence, offline migration, discovery of a newly
  provisioned shared database, and preservation of existing native storage.

## Shared CLI SQLite tests

- Run the live HTTP selection relation fixture independently with
  `WELITE_SHARED_RELATION_SCOPE=1 python3 tests/shrhttp.py`. Both linked and
  CLI SQLite passed on macOS with FerretDB. Export filters typed lookalikes
  and rejects duplicate keys, and clone preserves BSON and rolls back if
  the relation version changes during the transaction.

- Apple Silicon macOS passed all 282 embedded selection relation cases in
  each of four variants: linked and CLI SQLite, both with and without
  runtime checks. The suite covers TEXT and JSONB, typed keys and owners,
  duplicate shadows, and pinned relation descriptors and views.

- The full shared HTTP suite (`tests/shrhttp.py`) passed on macOS with CLI
  SQLite and the companion FerretDB build. It verified HTML4 sessions,
  shared Mongo and HTTP writes, BSON preservation, restart and session revocation.

- Preserve control bytes in SQLite CLI CSV output so session identity and
  streamed rows match linked SQLite. Session, scan and snapshot tests passed
  with both backends, including control bytes within a read snapshot. The
  focused live FerretDB case also verified that concurrent writes leave
  clone and export on one snapshot with CLI SQLite. The stream fixture also verified
  standard CSV fallback when the shell rejects the newer escape option.

- Give the shared HTTP fixture enough browser-session idle time to reach
  the locale checks after the REST-only cases. Check the HTTP status before
  asserting Arabic direction and language. The linked SQLite suite passed.

- Run the graph snapshot fixture's independent writer through the SQLite
  CLI so it works with macOS Python builds that lack extension loading.
  The focused run verified that concurrent writes leave clone and export
  pinned to one snapshot while updating the live source.

- Allow the view HTTP suite to run one SQLite backend at a time. The full
  `tests/view.py` suite passed on macOS with linked and CLI SQLite, covering
  both HTML views, attachment handling and watcher notifications. The
  CLI rerun also verified dropdown reordering and rollback, PDF search
  indexing and deletion, import recovery, and Azure DevOps CSV hierarchy.

- Check SQLite extension support before starting the shared HTTP suite and
  include WeLite's exit status and server log if startup fails.

## Shared custom-field policy on CLI SQLite

- Read policy in batches of 16 fields. The focused macOS CLI HTTP fixture
  verified all 70 fields in their original positions, with readable values
  preserved and protected values masked.
  The full linked SQLite HTTP suite passed with the same batch size.

## Language selection

- Sync six Colombian Spanish Blockly and Bots strings from the canonical
  WeKan catalog. The catalog comparison passed for all 773,170 texts.

- The Apple Silicon macOS tests verified flags and labels for all 255
  registered WeKan tags. Disk and embedded catalog tests also passed for
  language direction, negotiation, aliases, fallback, and path validation.

## Read-only WeKan data folders

- Compute snapshot SHA-256 digests in bounded chunks so the read-only
  data-folder tests also run on Python 3.9. On macOS, the full suite
  passed with linked and CLI SQLite against live and stopped FerretDB.
  It verified unchanged source files, grain ZIP recovery with WAL and
  single-database rollback journals, and rejection of invalid sidecars.

- Verified WebDAV attachment and avatar downloads through rclone on Apple
  Silicon macOS. Linked and CLI SQLite passed with live and stopped
  FerretDB, and the fixture confirmed that remote contents stayed unchanged.

- Verified GridFS downloads above 2 GiB on Apple Silicon macOS. Linked
  and CLI SQLite matched the expected HTTP Content-Length and SHA-256
  digest against live and stopped FerretDB, with source files unchanged.

- Verified GridFS downloads above 64 MiB on Apple Silicon macOS with
  linked and CLI SQLite against live and stopped FerretDB. The read-only
  suite confirmed that the source files were unchanged.

- Verify that grain ZIPs with a SQLite super-journal reference are refused
  without changing the source files. The read-only suite passed with
  linked and CLI SQLite against live and stopped FerretDB.

- Apple Silicon macOS passed the reader and HTTP suites with linked and
  CLI SQLite, against live and stopped FerretDB. The suite also checked
  Sandstorm grain ZIP recovery and confirmed that no source file changed.

## Embedded HTML4 server

- Apple Silicon macOS passed directory-free startup and administration on
  linked and CLI SQLite. The suite checked exact embedded assets and
  catalogs, translated sign-in, board and attachment pages, private SQL,
  and clean shutdown.

## Shared custom field storage

- The live FerretDB HTTP lifecycle suite passed on macOS with linked and
  CLI SQLite. It verified BSON null clearing, definition deletion with
  rollback on failure, and multi-board authorization and card updates.

- Apple Silicon macOS passed typed custom-field projection tests against
  177 Node.js date vectors and linked and CLI SQLite batch tests for FerretDB
  TEXT and JSONB. The tests covered missing and null values, malformed metadata,
  duplicate sources, and ownership in standard and runtime-checked builds.

## Native custom field storage

- Validate OpenProject dropdown-item labels, links, weights and flags.
  Native SQLite preserves this metadata through definition creation,
  reads and board export. Shared writes carry the metadata in the
  embedded option. The native HTTP suite and live FerretDB checks on linked
  and CLI SQLite verified rejection of malformed metadata without changes
  and a create, read, export and reimport round trip. The imported definition
  receives a new ID and retains its settings. Run the isolated shared check with
  `WELITE_SHARED_DEFINITION_ROUNDTRIP=1 python3 tests/shrhttp.py`.
  The native and shared linked and CLI SQLite HTTP checks also verify metadata
  replacement and clearing, rejection of malformed metadata, and rollback
  to the original option metadata after an injected write failure.
  The native test checks the stored option rows directly as well as the
  HTTP response, including after a failed replacement.
  OpenProject link and weight validation uses Pascal string checks so it
  has the same behavior on platforms without a system regex library.
  Normal and runtime-checked fixtures verify limits and malformed values.
  They also verify that OpenProject labels and short labels ending in an
  emoji are accepted at 500 UTF-16 units and rejected at 501.
  The native and shared linked SQLite HTTP checks verify that option
  renames preserve the OpenProject link, label, weight and weighting flag.
  The full native linked SQLite view suite verifies that a card-editor
  rename also preserves the imported link and weight when other options
  are added and removed in the same edit.
  The native editor also saves the submitted option order, preserves
  metadata during reorder, and refuses edits based on the old order.
  The native save also rechecks the previous order inside its write
  transaction so a concurrent reorder cannot be silently overwritten.
  The linked SQLite view suite injects a change to the final order and
  verifies that the editor rejects the save and rolls back every option.
  The shared FerretDB editor now saves the submitted array order as well,
  moving each option with its BSON type metadata. The live linked SQLite
  check verifies exact option preservation and stale-order rejection.
  The same live check covers placing a newly added option first while
  renaming a retained option and removing another, preserving the
  retained option's embedded BSON metadata.
  The native linked SQLite view suite and live shared linked and CLI SQLite
  tests verify that board JSON export retains the edited order and option
  metadata. The native linked SQLite suite and both shared backends verify
  that reimport preserves the edited option order and OpenProject metadata
  under a new definition ID.
  The native and shared suites also verify that the imported card's remapped
  field still selects the same option ID after reordering and reimport.
  The live linked and CLI SQLite tests inject a reorder write failure after
  a rename and verify restoration of the previous option order and BSON.
  Both backends also verify that the card editor can create the first
  option on an older field with absent settings while retaining unrelated
  typed BSON on the definition.
  The shared editor now lets users add a choice again after clearing the
  last option. Linked and CLI SQLite tests verify that clearing leaves an
  explicit empty array and preserves unrelated typed settings.
  The full native linked SQLite view suite verifies the same clear-and-add
  workflow. The native CLI SQLite run also passed the dropdown editor
  checks for reordering, export and reimport, rollback and clearing.
  Run just the shared editor cases with
  `WELITE_SHARED_DROPDOWN_EDITOR=1 python3 tests/shrhttp.py`.

- Add an optional metadata column to native dropdown items. Existing
  SQLite stores upgrade in place, and definition reads include stored
  option metadata. Normal and runtime-checked builds passed on linked
  and CLI SQLite, including repeated upgrades and reads of older options.

- Validate OpenProject choice bindings, empty-choice resources, comment
  keys, and scalar types when importing, creating, or updating custom-field
  definitions. The normal and runtime-checked settings tests cover valid
  values and malformed identifiers or unsupported types.
  The native HTTP suite also verifies a create/read round trip for these
  settings and the Jira and OpenProject Boolean settings, and confirms
  invalid requests leave stored records unchanged.

- Validate Jira and OpenProject Boolean custom-field settings against
  WeKan's schema on import and definition create and update. The normal
  and runtime-checked settings tests accept both Boolean values and reject
  numeric, string and null substitutes.

- Apple Silicon macOS passed native dropdown storage and schema upgrades
  on linked and CLI SQLite, with both standard and runtime-checked builds.
  The tests distinguished missing, empty, and ordered choices and verified
  concurrent upgrades and refusal of incompatible or shared stores.

## HTML4 and HTML5 HTTP tests

- Preserve notification arrays when marking all entries read or removing
  an entry. SQLite builds that drop the JSON subtype across a subquery now
  store an array instead of a string. The CLI SQL probe and the full
  HTML4 and HTML5 HTTP suite passed on macOS with linked and CLI SQLite.

- Set the notification grouping explicitly when testing the ungrouped
  read state. Keep the grouped display check and assert the identity and
  read state of each rendered row. The linked SQLite view suite passed.

- Match the exact date class in the denied date-write regression so
  similarly named filter controls cannot trip the assertion. The full
  linked SQLite view suite passed over HTTP on Apple Silicon macOS.

## HTML4 browser tests

- The native list relocation and boundary tests passed on Apple Silicon
  macOS with linked and CLI SQLite.

- Give the CLI SQLite admin test fixture a four-hour default idle window.
  The full macOS CLI admin and Chromium rerun passed with that default.
  The standalone idle-expiry test passed on linked and CLI SQLite.

- The full SQLite CLI admin and Chromium suite passed on macOS with a
  longer session idle window for the slower backend. It verified Arabic
  board and Designer navigation, RTL widgets and tables, cookie-free
  selection editing and deletion, and History restoration.

- The macOS SQLite CLI run passed Chromium checks for home and published
  board language, the 320-pixel board viewport, minimap navigation, and
  localized selection editing without JavaScript or cookies.

- Restore Arabic navigation coverage for the native board and Designer
  forms. The full linked SQLite admin suite passed on macOS, including
  Chromium without JavaScript or cookies, physical RTL board and minimap
  navigation, selection moves, and locale retention through Designer save.

- Verify HTML4 selection edit and save through the returned board form.
  Chromium passed Finnish, Arabic and Hebrew captions and preservation
  of UTF-8 titles and descriptions with JavaScript and cookies disabled.
  The same macOS run passed physical RTL board-widget and table cases.

- Verify localized board controls through HTML4 forms. Chromium checked
  Finnish, Arabic and Hebrew navigation, minimap position, list expansion,
  subtask state, and a 320-pixel viewport without JavaScript or cookies.

- Verify published board-list navigation through its HTML4 form. Chromium
  checked locale retention, private-board visibility, and signed widget
  form state with JavaScript and cookies disabled.

- Update the Chromium home-language test for form-based navigation.
  Arabic, Finnish, and Hebrew cases passed with JavaScript and cookies
  disabled, including private-board visibility and translated sign-in.

- Update the Chromium board test for form-based navigation and the current
  minimap. On macOS, with JavaScript and cookies disabled, the test passed
  both JSON downloads, card movement, viewport navigation, and restoration
  of a deleted list and its cards.

## Shared browser coverage

- Mirror board search step arrows on right-to-left pages. Chromium and
  macOS WebKit verified arrow direction and next and previous result
  navigation in Arabic and English.

- Mirror the History back arrow on right-to-left pages. Chromium and
  macOS WebKit verified the arrow direction and return to the board in
  Arabic and English.

- Position import and export checkmarks according to the page direction.
  Chromium and macOS WebKit verified the checked Trello people option in
  Arabic and English.

- Follow the page direction for minicard completion spacing, comment and
  activity author spacing, and cover menu labels. Chromium and macOS WebKit
  verified minicard completion and comment author spacing in Arabic and English.

- Align custom field settings, copy controls and picker text with the
  page direction. Chromium and macOS WebKit verified Arabic and English.

- Align checklist assignee controls with the page direction. Chromium and
  macOS WebKit verified the control at the end of the item row and menu
  text aligned to the start in Arabic and English.

- Verified the embedded Office viewer in Chromium and macOS WebKit on
  Apple Silicon. Uploaded DOCX, XLSX, and PPTX files opened in the Office
  overlay with the external public directory absent.

- Verify overtime and due-completion changes in Card History. Chromium and
  macOS WebKit passed REST changes in both directions, the displayed Yes/No transitions,
  and restoration of both saved values.

- All 177 registered cases selected by the History spec filename pattern
  passed in macOS WebKit on Weddy and WeLite. The run covered History
  read scope, recovery notices, Scrum checkpoints and card and list replay.

- Verify requester and assigner changes in Card History. Chromium and
  macOS WebKit passed recording, named summaries, undo, redo and restore.
  WeLite verifies the saved values directly after writing through SQLite views.

- Verified the upstream linked String Template spec against Meteor in
  Chromium. The linked card refreshed its source title, left inaccessible
  placement tokens unresolved, and kept the private list and swimlane out
  of the client collections.

- Cover date-recency restoration from a WeKan filter preset. Chromium and
  macOS WebKit verified both recency controls and that an unavailable
  provider leaves the active filters intact.

- Create and replace board presets in WeKan’s shared savedCardFilters
  collection. Chromium and macOS WebKit verified the shared record ID,
  replacement by name, reapplying after reload and owner isolation.

- Delete owned WeKan saved filter presets.
  Chromium and macOS WebKit verified removal from savedCardFilters and
  rejection of attempts to delete another owner’s preset.

- Restore supported saved filter presets from WeKan.
  Chromium and macOS WebKit verified applying a savedCardFilters record,
  owner isolation, and rejecting an unsupported version.

- Save private board filter presets.
  Chromium and macOS WebKit verified saving, reapplying after reload,
  replacing by name, deleting, and keeping presets private to their owner.

- Refresh active movement filters when history changes.
  Chromium and macOS WebKit verified that adding, deleting or redating a
  movement event updates the filtered board without a manual reload.

- Use local midnight for recorded movement filters.
  Chromium and macOS WebKit verified both midnight boundaries across a
  daylight-saving transition and preserved the range on reload.

- Filter cards by recorded movement dates.
  Chromium and macOS WebKit verified earlier moves, board scope, inclusive
  UTC dates, reversed-bound validation and clearing the filter.

- Keep keyboard focus when cycling a label filter.
  Chromium and macOS WebKit verified that repeated Space presses cycle
  through include, exclude and clear without refocusing the control.

- Filter board cards by member, assignee and creator.
  Chromium and macOS WebKit verified keyboard selection, combining roles,
  matching unassigned cards and keeping selections across a reload.

- Add Today, Tomorrow, This week and Next week due-date presets.
  Chromium and macOS WebKit verified local day and week boundaries across
  a daylight-saving transition and a Saturday week start.

- Add No due date and Overdue board filters.
  Chromium and macOS WebKit verified keyboard selection, clearing the
  filter and excluding cards without due dates from Overdue.

- Give card titles a full-width editing area.
  Chromium and macOS WebKit verified editing across the title, cancelling,
  and dragging from the header row or dedicated handle according to preference.

- Honor the desktop drag handle preference in popups.
  Chromium and macOS WebKit verified dragging Card Actions, the due-date
  editor and the member menu with handles enabled and disabled.

- Make the Board View Settings popup movable and resizable.
  Chromium and macOS WebKit verified dragging the title, resizing by
  pointer and keyboard, and keeping the popup within the viewport.

- Rename lists with multiline titles.
  Chromium and macOS WebKit verified that list headings preserve line
  breaks and the editor saves the updated multiline title.

- Offer multiline list creation from the list menu.
  The shared Chromium and macOS WebKit test verified paste order and
  omission of blank lines.

- Create one multiline swimlane or one per nonblank line.
  Chromium and macOS WebKit verified preserving line breaks and inserting
  swimlanes in paste order above or below the selected swimlane.

- Preserve line breaks when renaming swimlanes.
  Chromium and macOS WebKit verified the display, saved value, and
  reopening the multiline editor.

- Offer one multiline title or one list per nonblank line in the inline
  list composer. Both apps passed seven shared Chromium and macOS WebKit
  cases covering inline lists, cards, boards, and localized card controls.

- Show spent time as a duration on open cards.
  The shared spent-time test passed in Chromium and macOS WebKit,
  displaying a fractional-hour value as `2m5s`.

- List the due-date key in keyboard shortcut help.
  Chromium and macOS WebKit verified opening the help from the header
  or pressing `?` with keyboard shortcuts enabled.

- Honor the due-date shortcut while a card is opening.
  Chromium and macOS WebKit verified that the editor opens for the requested
  card after a delayed response and closes with the card details.

- Edit due dates from hovered minicards with `d`.
  Chromium and macOS WebKit verified opening the picker, saving and
  reopening a date while keeping card details closed, and honoring the
  keyboard preference.

- Open the due-date editor on an open card with `d`.
  Chromium and macOS WebKit verified adding and reopening a due date,
  respecting the keyboard preference, and typing in an editor.

- Filter cards due in the previous week or next month.
  Chromium and macOS WebKit verified local calendar boundaries, two
  start-of-week settings, switching presets and clearing the due filter.

- Add a full-screen control beside the header logo.
  Chromium and macOS WebKit verified entering and leaving full screen,
  reflecting browser exits, and hiding the control when the API is disabled.

- Show a single visible comment as plain text in the minicard badge tooltip,
  or a localized count for multiple comments. Shared Chromium and macOS
  WebKit cases passed for administrators and read-only members and verified
  that a foreign board comment does not contribute to the badge.

- macOS WebKit passed the shared custom date-range and recency preset
  cases, including inline validation and clearing the filters.

- Choose an inclusive date range for any of seven card date fields. The
  shared Chromium case verifies one-sided ranges, optional missing dates,
  reversed-bound validation, retained selections, and clearing.

- Filter cards with creation and modification recency presets. Chromium
  verified combined filters, retained selections, and clearing in both apps.

- Compare card modification dates with `@modifiedAt` in Advanced Filter.
  The shared Chromium case verified a two-bound query in both apps.

- Anchor the desktop card panel beside its minicard before first paint.
  All four cases passed on Chromium and macOS WebKit for preferred and fallback sides in
  left-to-right and right-to-left layouts in both apps.

- Keep the open card mounted and in position while saving or deleting
  Received, Start, Due, or End dates. All four shared cases passed on
  Chromium and macOS WebKit in both apps.

- Show a visible error when a Bots action fails. Chromium verified that a
  rejected card move stays in its original list and reports the failure. A
  successful retry from the same view saves the move and clears the alert.

- Verify embedded Blockly assets on macOS with six Chromium cases covering
  real rule editing and execution, admin permissions, and interactions in
  Valencian, Finnish, and Arabic.

- Show recent events from visible bot runs in the Activity sidebar.
  Chromium verified the event text in both apps.

- Verify that runs on cards in archived swimlanes stay out of the Bots
  sidebar and summary, and that direct links do not open those drawers.

- Keep cards in archived swimlanes out of Bots columns, including cards
  whose own archive flag is unset in older boards. Chromium verified the
  behavior in both apps.

- Drag cards between lists in the Bots view using the board’s existing
  move method. Chromium verified the saved destination, preserved swimlane,
  and position after existing destination cards in both apps.

- Verify that disabling webhooks hides the Bots link and opens the Rules
  list for direct Bots URLs. Blocks stays available.

- Verify that a late Stop request preserves completed and failed runs,
  including their original timestamps and recorded events.

- Return the saved final status if a concurrent request finishes a bot run
  during Stop. The shared Chromium case confirms eight simultaneous Stop
  requests return stopped and record one event in both apps.

- Verify that retrying Stop returns the stopped status and preserves the
  original timeline entry without duplicating it.

- Show a card label and its color in the Bots columns. The shared Chromium
  case passed in both apps.

- Show card numbers and ages in the Bots board columns. The shared
  Chromium case passed in both apps.

- Verify that ordinary board members cannot stop a bot run. The shared
  Chromium case confirms the server rejects the request and preserves the
  running status in both apps.

- Show recorded token totals and dollar costs in the Bots drawer. The
  shared Chromium case passed in both apps.

- Show a pending bot question on its card and use WeKan’s translations for
  the run status and sidebar summary.

- Show the latest recorded bot progress on the running card and in the Bots
  sidebar. The shared Chromium case passed in both apps.

- macOS WebKit passed all 12 shared Bots cases, including archived-card
  filtering, recovery from a rejected card move, integration management,
  run history, pending questions, stop handling, and the webhook switch.

- Record a timestamped stop event in the Bots drawer and retain the latest
  50 run events. Chromium verified the stop event in both apps.

- Let board admins mark an active bot run stopped from the card drawer.
  Chromium verified the persisted status in both apps.

- Show card comments alongside recorded bot events in the Bots drawer,
  ordered by time. The shared Chromium case passed in both apps.

- Open a card from the Bots sidebar to read the latest run’s recorded
  events. The shared Chromium case passed in both apps.

- Show existing bot run status on its board card and list active runs in
  the Bots sidebar. The shared Chromium case passed in both apps.

- Open Bots directly from Board Settings. Both Rules menus hide the Bots
  link when webhooks are disabled. The board navigation passed in Chromium.

- Let board admins add and remove bot integrations in Rules. The shared
  Chromium flow passed in both apps.

- Show registered bots and their enabled state in Rules. The view displays
  the bot host and keeps tokens and endpoint paths out of the browser.

- Show active board cards in their list columns in the Rules Bots view.
  The shared Chromium case passed in both apps.

- Resolve the legacy `ca@valencia` profile value to Valencian and use its
  Blockly messages. All 102 localized Blocks cases passed in Chromium in
  both apps. macOS WebKit also passed the Valencian, Finnish, Arabic and
  Central Kurdish cases in both apps.

- Close the board sidebar when opening Rules Blocks so it cannot cover the
  workspace. Chromium verified Arabic and Central Kurdish in both apps.

- Add the localized Blockly Blocks view for board admins. It opens from
  Rules, edits existing single-action rules, and saves new executable rules.
  Compound rules keep their existing form editor. Chromium also verified
  drag, field editing and context menus in nine locales.

- Hide empty card detail sections and their separators. The shared case for
  #6696 verifies Date, Members, and Time in both apps on Chromium and macOS
  WebKit.

- Verify legacy archived swimlanes (#6927) in Chromium and macOS WebKit. A card whose swimlane
  was archived stays out of the first active swimlane before, during and
  after opening the archive sidebar.

- Keep the inline Add List form open after saving and move it after the
  new list. Escape closes it before or after saving. The shared
  case for #6865 passed in both apps on Chromium and macOS WebKit.

- Show a localized notice for an unanswered keyboard undo or redo on the
  board. Retry reuses the saved request ID and Forget clears it from the
  current tab. The shared spec passed in 67 locales in both apps on
  Chromium and macOS WebKit.

- Chromium verified that a client collection write can clear a card title
  and that History can undo and redo the edit in both apps.

- Six card-clearing and list-deletion History cases passed in macOS WebKit
  on WeLite and Weddy, including restoring a deleted list and its cards.

- Run all four shared card-clearing History cases. Chromium verified title
  and description undo and redo, whitespace-only titles and repeated clears
  in both apps.

- Restore original Linear CSV text when an apostrophe was added for
  spreadsheet safety. Chromium verified that the exported quoted text
  reimports as the original card description.

- Name unsupported Linear CSV columns in import recovery. The shared
  Chromium case verifies that recognized fields still import.

- Report untitled Linear CSV rows in import recovery. Chromium verified
  the row number and that the titled issues still import.

- Import Linear rows with blank issue IDs while preserving their parent
  links. The shared Chromium case includes an ID that would otherwise
  collide with a generated ID.

- Import Linear issues with a blank status into the No status list. The
  shared Chromium case verifies that this status is also exported.

- Include the invalid Linear estimate in import recovery. Chromium verified
  that the issue still imports and exports with a blank estimate.

- Report unsupported Linear CSV priorities without storing them on the
  imported card. The shared Linear and ClickUp Chromium cases passed.

- Validate Linear CSV due dates during import. Chromium verified that a
  malformed Due Date is reported and exports as a blank cell.

- The Sprint Report History replay passed in macOS WebKit on both apps,
  including the notice shown when the available history is incomplete.

- The interrupted Scrum import recovery test passed in macOS WebKit on
  both apps. It verifies refusal after a newer card edit and successful
  recovery once the conflict is cleared.

- The Pivotal Tracker stories CSV case passed in macOS WebKit on both apps,
  covering states, labels, comments and tasks.

- Report malformed Linear CSV timestamps in import recovery. The shared
  Chromium case verifies that an invalid Updated value is reported and
  the issue still imports.

- All three daily Scrum History cases passed in macOS WebKit on both apps.
  They cover measured estimates, assigned-card access, scoped exports,
  stale report responses and truncation of the recent history window.

- Verified in macOS WebKit that reimporting a Linear CSV downloaded with
  the Archive option restores the archived issue and its original timestamp.

- Offer Linear CSV with archived issues in the board export menu. Chromium
  verified that the menu link downloads the archived issue and timestamp.

- Support `archived=true` on Linear CSV downloads. Chromium verified that
  the default exports active issues and that archive timestamps follow
  date selection.

- Import archived Linear issues with their archive status and original
  timestamp. Chromium verified that they stay out of active CSV exports.

- The Wrike workbook round trip passed in macOS WebKit on both apps,
  preserving selected blocking dependencies and omitting excluded ones.

- Import Linear Updated as the card modification timestamp and return it
  on CSV export. Chromium verified UTC conversion and date selection.

- Preserve Linear SLA status as text through CSV import and export. Chromium
  verified the round trip and omission when custom fields are excluded.

- Preserve Linear initiatives as text through CSV import and export. Chromium
  verified comma-containing values and custom-field selection.

- All ten card drag-sort cases passed together in Chromium through the
  normal test manifest. All nine applicable cases also passed in macOS
  WebKit. The raw-touch case requires Chromium CDP.

- Enable the shared long-list drag test. Chromium verified that dragging
  a card near the bottom scrolls the board and saves the reordered card.

- Enable the shared card-drag panning regression. Chromium confirmed that
  a drag away from the viewport edges leaves the scroll positions unchanged.

- Verify card placement while a drag move is awaiting the server. Both
  Chromium cases passed, covering moves across lists and within a list.

- Enable the shared drag regression for lists that have been collapsed and
  expanded. Chromium verified moves into and out of the list before and
  after reloading the board.

- Enable the shared Mobile Mode alignment case. It passed in macOS WebKit
  on WeLite and Weddy, alongside both desktop card-drag cases.

- Hide desktop swimlane drag handles while the board disables swimlane
  dragging. Chromium verified that re-enabling it restores the handles.

- Three History cases passed on WeLite and Weddy in macOS WebKit. They
  cover checklist edit previews and undo/redo, and restoration of BSON dates
  while retaining date-shaped text.

- The shared board drag settings suite passed all 70 Chromium cases through
  the normal WeLite manifest, including translated labels and independent
  settings persistence after reloading the board in 67 locales.

- Suppress minicard pointer dragging when the board disables card dragging.
  Chromium verified a disabled pointer drag and a successful explicit move.

- Verified in Chromium that disabling checklist item dragging keeps items
  in place on minicards and open cards, with and without desktop handles.
  Re-enabling dragging restores reordering.

- Run the shared board drag settings test. Chromium verified that a board
  with card dragging disabled still accepts explicit menu moves.

- Preserve Linear triage timestamps through CSV import and export. Chromium
  verified UTC normalization and omission when custom fields are excluded.

- Preserve Linear project IDs as text on CSV import and export. Chromium
  verified leading zeros and omission when custom fields are excluded.

- Four card custom-field tests passed in macOS WebKit on WeLite and Weddy.
  They cover checkbox edits and removal, currency saves, date tooltip labels
  and layout persistence.

- Five shared tests passed in macOS WebKit on WeLite and Weddy, covering
  avatar URLs under a mounted path, same-origin lazy loading, password
  submission by click and Enter, and session revocation after a password change.

- Verified checkbox custom-field toggling, editing and removal from a card
  in Chromium on WeLite and Weddy.

- Verified the card dependency REST suite in Chromium on WeLite and Weddy,
  including create, read, update, delete, type/color/icon validation and
  rejection of unauthenticated requests.

- The shared Linear and ClickUp CSV cases passed in macOS WebKit, covering
  imported task details and the selected fields returned on export.

- Preserve Linear creator names on CSV import and export. Chromium verified
  the original name and a blank Creator column when people are excluded.

- Preserve Linear project names, cycle names and numeric estimates in CSV
  round trips, including cycle names on issues without a Scrum assignment.
  The shared Linear and ClickUp Chromium cases passed.

- Preserve Linear creation and start timestamps on CSV import. Shared
  Chromium coverage verified the round trip and omission when dates are excluded.

- Preserve Linear completion and cancellation dates on CSV import. Shared
  Chromium coverage verified that the two dates return to the correct
  columns on export.

- Report invalid and reversed Linear cycle dates separately during import.
  Shared Chromium coverage verified that the cycles survive and export
  with blank dates.

- Report untitled OpenProject sprint and version links in import recovery.
  Shared Chromium coverage verified the version-link diagnostic and that
  its work package still imports.

- Resolve OpenProject import links with trailing slashes. Shared Chromium
  coverage verified parent, sprint and version assignments.

- Resolve OpenProject sprint and version links using records embedded
  anywhere in the work-package collection. Shared Chromium coverage verified
  a sprint record embedded in a different package from the one linking to it.

- Accept OpenProject imports with a top-level elements array. Shared Chromium
  coverage verified that work packages survive when their completed sprint
  is skipped because the export lacks Scrum snapshots.

- Import OpenProject story points as numeric card fields. The shared
  Chromium round trip verified positive, zero and missing values.

- Import OpenProject relations from both arrays and HAL collections. Shared
  Chromium coverage verified blocking direction and deduplicated export.

- Read OpenProject collection-level custom-field schemas on import and
  preserve numeric and checkbox values. Shared Chromium coverage verified
  the imported field names and types.

- Import OpenProject work-package positions as Scrum backlog ranks.
  The shared Chromium round trip verified rank order and unranked cards.

- Import OpenProject sprint and version links as Scrum assignments. The
  shared Chromium round trip verified sprint dates, closed version state
  and work-package links.

- Export the selected Jira creator custom field as the native Jira issue
  creator. Shared Chromium coverage verified import, export and selection.

- Preserve valid Jira creator display names in the Jira creator custom
  field on JSON import. The shared Chromium case verified the stored value.

- Skip Linear cycles containing only completed or canceled issues because
  the CSV lacks sprint snapshots. Shared Chromium coverage verified that
  the issues are still imported without a sprint assignment.

- Import Linear cycles and project milestones as Scrum sprints and
  releases. The shared Chromium round trip verified issue assignments,
  cycle dates and export field selection.

- Import Pivotal Tracker iterations with unfinished stories as planned
  Scrum sprints. Preserve story assignments and dates and record why
  accepted-only iterations are skipped. The shared Chromium round trip passed.

- Export OpenProject blocking relations between selected work packages.
  Shared Chromium coverage verified direction, deduplication and omission
  when dependencies are excluded.

- Export native OpenProject work-package estimate, progress, story points
  and spent time. Shared Chromium coverage verified their values and
  independent date and custom-field selection.

- Include selected custom fields in OpenProject work packages and embed the
  field schema. Shared Chromium coverage verified text, numeric and checkbox
  values and omission when custom fields are excluded.

- Map Scrum backlog ranks to OpenProject work-package positions. Shared
  Chromium coverage verified rank order and omission when Scrum is excluded.

- Use the first Scrum release assignment for Linear milestones and
  OpenProject versions, with support for legacy single-release cards.
  Shared Chromium coverage verified Linear, OpenProject and GitLab exports.

- Export GitLab iterations from native SQLite boards and load planning only
  when Scrum is selected. Shared Chromium and native HTTP checks verified
  that the export includes selected planning and omits it otherwise.

- Export selected Scrum sprints and releases as OpenProject sprints and
  versions. Shared Chromium coverage verified dates, work-package links,
  and omission when Scrum is excluded.

- Export selected Scrum sprints and releases as Linear cycles and project
  milestones. Shared Chromium coverage verified cycle numbering and dates,
  milestone references, and omission when Scrum is excluded.

- Export selected Scrum sprints as Pivotal Tracker iterations with start
  and end dates. The shared Chromium test verified numbering, unassigned
  stories, and omission when Scrum is excluded.

- Preserve additional selected fields in Kanboard task descriptions. The
  shared Chromium test verified field selection and native reference.

- Verify that Zenkit exports preserve selected multi-select option names as
  arrays, including option names with commas.

- Preserve additional selected fields in TickTick task content. The shared
  Chromium test verified field selection and native folder and priority.

- Preserve selected custom fields in MeisterTask CSV notes. The shared
  Chromium test verified independent selection of fields and descriptions.

- Preserve selected custom fields in Todoist CSV descriptions. The shared
  Chromium test verified independent selection and multiline CSV quoting.

- Preserve selected custom fields in Nextcloud Deck card descriptions. The
  shared Chromium test verified independent selection of fields and descriptions.

- Map selected Priority fields to todo.txt priority. The shared Chromium
  test verified active and completed priority syntax and label fallback.

- Preserve selected custom fields in Kanri card descriptions. The shared
  Chromium test verified independent selection of custom fields and descriptions.

- Preserve selected custom fields in Nullboard notes. The shared Chromium
  test verified independent selection of custom fields and descriptions.

- Preserve selected custom fields in Markdown exports. Shared Chromium
  coverage verified independent field selection and escaping of checklist
  syntax in multiline values.

- Preserve selected custom fields in Leo card bodies. Shared Chromium
  coverage verified field selection and XML escaping for Leo and OPML.

- Preserve selected custom fields in OPML notes. The shared Chromium test
  verified inclusion, omission and XML escaping.

- Export selected custom fields to Taskwarrior. Map Priority and Project
  to Taskwarrior attributes and preserve extra values in the WeKan description.
  The shared Chromium case verified field selection and label fallbacks.

- Preserve selected custom fields in Vikunja exports. Map Done, Priority
  and Percent Done to native task fields and keep other selected values in
  task descriptions. The shared Chromium case verified field selection.

- Preserve selected fields in Super Productivity exports. Priority and
  Time estimate (hours) use native fields, and other values go in notes.
  The shared Chromium test verified inclusion and omission.

- Preserve selected custom fields in Tasks.org exports. Export Priority and
  Estimate (hours) to native task fields and other selected values to notes.
  The shared Chromium case verified inclusion and omission.

- All six selected-column CSV and TSV export cases passed in macOS WebKit
  on Weddy and WeLite. They cover default columns, board access and the
  export menu's column checkboxes.

- macOS WebKit verified board exports without archived items and the
  export popup's JSON option on Weddy and WeLite.

- Chromium verified that cross-board card copies can use a board-wide list
  or a list in the selected destination swimlane.

- All 13 external-export cases passed in macOS WebKit on Weddy and WeLite,
  covering Kanboard and Asana comments and checklists, CSV field selection,
  and Azure DevOps Boards and Microsoft Lists downloads from the board menu.

- Show class of service, MoSCoW priority and WSJF on minicards. Chromium
  and macOS WebKit verified the badges on regular and readable linked cards.

- Render the Blocked minicard badge when enabled in Card Settings. Chromium
  verified regular and readable linked cards, hidden sources, and clearing
  the status against the shared Weddy fixture.

- Five linked String Template cases passed in macOS WebKit. They cover
  source context in both card views, cross-board refresh of titles, formats
  and values, unresolved placement tokens, and clearing source context
  after access is revoked.

- Bundle the pinned WeKan Office viewer and license notices in the default
  embedded release build. Directory-free HTTP tests on linked and CLI SQLite
  verified the DOCX, XLSX and PPTX module and WebAssembly bytes and MIME types.
  Chromium and macOS WebKit verified all three uploads render fixture text
  and close cleanly using the embedded assets. Both browser manifests list the shared fixture.

- Open Office previews when the viewer assets are staged. Chromium verified
  that uploaded DOCX, XLSX and PPTX files render fixture text and that
  closing the overlay removes the preview.

- Allow the browser runner to stage Office viewer assets in a temporary
  public tree. The Chromium attachment suite passed with staging enabled.

- Serve JavaScript modules and WebAssembly with their browser MIME types.
  Embedded HTTP tests verify headers and asset bytes on both SQLite backends.
  A local disk-serving HTTP check also verified both asset types.

- Accept weak, wildcard and list forms of If-None-Match on authorized
  attachment originals and thumbnails.

- Match the signed-out attachment response expected by the upstream
  thumbnail spec. Both cases passed in macOS WebKit and Chromium, covering
  WebP output, access rules, private cache headers and conditional responses.

- Revalidate authorized HTML5 attachment downloads with a content ETag.
  Linked and CLI SQLite HTTP tests verify 304 responses, private cache
  headers, byte range responses, and refusal of unauthorized requests. A
  matching strong If-Range validator also allows a partial download. Linked
  and CLI SQLite HTTP checks verify matching, weak and stale validators.
  The linked suite also verifies 403 for missing or invalid credentials.

- Revalidate authorized thumbnails with a content ETag and private cache
  policy. Linked and CLI SQLite HTTP tests verify a bodyless 304 and confirm
  that an unauthorized request with the same ETag is still refused.

- Seed the shared thumbnail browser fixtures in WeLite's hashed attachment
  directory. Both cases now reach their cache policy assertions.

- Hide unsupported calendar choices in Member Settings while preserving the
  saved selection. All 33 shared calendar cases passed in macOS WebKit.
  Chromium also passed the six localized Hijri settings cases.

- The [shared RTL calendar test](https://github.com/wekan/wekan/commit/e56248136b)
  passed in macOS WebKit. It checks the bottom-left resize grip and drags
  the popup inward to verify physical pointer movement.

- Six shared macOS WebKit cases passed for global search. They cover localized
  description and exact card-number matching, combined board, list and
  swimlane filters, keeping the query after a card move, and help examples
  in Latin, Corsican and Southern Sotho.

- macOS WebKit passed seven upstream profile and language cases in the HTML5
  view. They cover saving a first email address, permitted username changes,
  language preference, flags in left-to-right and right-to-left layouts,
  and Venda and Central Atlas Tamazight board labels.

- Move keyboard focus to the first Board View option when its popup opens.
  WebKit checks that the option is unobscured and Escape restores focus
  to the opener.

- WebKit tabs through the default board and checks that focused controls
  are unobscured at their center.

- Improve Add Card contrast, use native card section buttons and enlarge
  the custom-fields layout control. The shared WebKit axe scan checks
  the default board and opened card, and Enter and Space toggle Activities.

- Use a banner for the signed-in header, improve default board header
  contrast, and enlarge the Home, collapse and swimlane History targets.
  The shared WebKit axe check passes on the header controls.

- Use a banner landmark for the signed-out header. The shared WebKit axe
  scan verifies the default sign-in and registration forms.

- WebKit verifies that Haitian Creole checklist rule labels describe
  unchecking an item or all items and that the bulk uncheck option can
  be selected.

- Stream attachment byte ranges for seeks and resumed downloads. The shared
  WebKit tests verify bounded and suffix ranges, unsatisfiable ranges, and
  a full download when If-Range is stale. Native HTTP tests verify byte
  ranges and the same fallback on HTML4 and raw REST downloads.

- Calendar selections from the Board View menu persist per user and per board.
  WebKit checks reopening the board, switching back to Swimlanes, isolation
  from a second board, and refusal of an unknown view.

- The Time report fills the board content area at 1440 px and 375 px in
  WebKit on WeLite and Weddy.

- Sign in with an email address through the existing password checks.
  WebKit also verifies username sign-in, logout, wrong-password refusal,
  board creation and private board visibility. Native HTTP tests verify
  case-insensitive email lookup and reject addresses shared by two accounts.

- Board admins can patch and reset integration webhook preferences
  through setNotificationDelivery. WebKit verifies those updates in
  the shared store and rejects setting an email channel on an integration.
  Native SQLite HTTP coverage verifies persistence, reset, and refusal
  for members without board administration.

- Site admins can update shared-store notification defaults through
  setNotificationDelivery. WebKit checks partial updates, channel reset,
  and refusal for ordinary members. Native SQLite also persists and resets site
  defaults and uses the saved tray grouping when no override applies.

- Board admins can update notification settings through setNotificationDelivery.
  WebKit checks partial webhook updates and resetting the channel.

- Board admins can save notification preferences from the board menu.
  WebKit checks webhook text, payload fields, grouping, and email grouping.

- Support member updates through setNotificationDelivery. WebKit verifies
  partial updates, clearing individual fields, and resetting a channel.

- Edit member notification preferences and webhook identity visibility on
  the profile page. WebKit verifies saving an email schedule, restoring
  inherited defaults, and hiding the member's identity from webhook settings.

- Run the shared REST fixture for login, board and card reads, card
  creation, editing and deletion, and access checks.

- WebKit verifies Rules trigger and action edits in place and the workflow
  palette's drag-and-drop controls for building and editing rules.

- WebKit verifies Rules CSV round trips, Trello Butler imports, and n8n
  and Node-RED workflow imports. The fixture checks unmapped steps and
  confirms invalid input creates no rules.

- WebKit verifies single and multi-card drags between lists, drops outside
  valid targets, and live card updates in another board tab.

- Record a History checkpoint when undoing or redoing list deletion.
  WebKit verifies that Ctrl+Z restores the list and adds a History row,
  while Ctrl+Z in a text field leaves the board alone. Ctrl+Shift+Z deletes
  the list again, and the next undo restores it with a new History row.
  The fixture checks that replay restores only cards from the list deletion batch.

- Choose fields when importing a WeKan export from a card, list, or
  swimlane menu. WebKit verifies that deselecting Comments excludes
  source comments from JSON and ZIP card imports, and that Close dismisses
  the import popup without adding a card.

- Import WeKan JSON and ZIP exports from Card Actions. The shared WebKit
  fixture verifies that the imported card lands below the selected card
  in the same list and swimlane.

- Import WeKan JSON and ZIP exports from the swimlane menu. The shared
  WebKit fixture verifies that the new swimlane and its cards land after
  the selected swimlane.

- Import a WeKan JSON or ZIP export from the list menu. WebKit verifies that
  the new list is inserted immediately after the selected list with its
  exported cards, and that malformed JSON leaves the board unchanged.

- WebKit verifies scoped list and swimlane exports from their menus,
  including the list's field selection and JSON, Excel, and PDF links.

- Render editable text fields with the Markdown viewer, preserve shared
  dropdown option order, and save String Template editor values as arrays,
  including edits to values previously stored as JSON strings.
  Both card custom-field editor tests pass in WebKit.

- Name the checklist export popup for its scope and remove cleared item
  assignees from shared Mongo documents. WebKit verifies scoped JSON, Excel
  and PDF exports, renaming, editing, deletion, moving and copying checklists,
  item assignment and deadlines.

- The shared WebKit fixture verifies that a live board refresh preserves
  whether the Scrum metadata editor is open or closed on the current card.

- Open Set width from the list menu and toggle automatic list width. WebKit
  verifies on and off, resize handles, and refusal for read-only members.
  In personal mode, the preference survives reload without changing the
  board setting or another member's view. The same fixture verifies that
  a manually entered width survives reload and applies only to its list.

- Route Time report card titles through the Markdown viewer. The upstream
  WebKit spec verifies headings, emoji, plain-text display, and link settings.

- The shared WebKit gallery fixture uploads a PNG from the card, opens it
  from its attachment tile and closes the image viewer.

- Adding or moving a card from Table view returns to the current search,
  sort, grouping, and page. WebKit verifies those options after a move
  and shows the card under its new swimlane.

- Table pagination displays the current and total pages for the filtered
  board. A page beyond the available results shows the last page. WebKit
  verifies both page counts and the out-of-range behavior.

- Table add and move forms offer lists compatible with the selected
  swimlane. WebKit verifies that changing lanes selects a valid list.

- Table view provides a Move control for changing a card’s list and
  swimlane on the same board. WebKit verifies the saved list and swimlane
  after a cross-swimlane move and the return to Table view.

- Members with write access can add a card from Table view by choosing
  its list and swimlane. WebKit verifies the saved destination and return
  to Table view.

- Opening and closing a card from Table view preserves table search, sort,
  page, swimlane grouping, and board filters. The focused WebKit case
  verifies that closing the card returns to the same Table results.

- Table view displays sortable member, assignee, and label columns.
  WebKit checks the three cells and verifies that a label search finds
  the tagged card.

- Table view can wrap card titles and group rows by swimlane. WebKit
  verifies that wrapping survives reload and that swimlane grouping preserves
  search and remembers both enabled and disabled states on a fresh visit.

- Table view supports sorting, search across card titles, lists, swimlanes
  and labels, and 25-card pagination. The WebKit fixture verifies both
  navigation directions, ascending and descending title order, and search.

- Board View includes a Table that lists active cards with their list,
  swimlane, start date, and due date and applies existing board filters.
  Both projects register the full settings reorder spec. Both cases and
  the focused Table navigation check passed in macOS WebKit.

- Board administrators can reorder available views by drag or keyboard.
  The order persists and controls the Board View navigation menu. WebKit
  verifies both gestures, persistence, menu order, and optional handles.

- Board Settings / Card drag and keyboard reordering passed in macOS
  WebKit and is registered in the WeLite manifest.

- The addSubtaskCard method uses the existing subtask write and returns the
  created card ID. The shared landing-list case passed in macOS WebKit and
  verifies the parent board’s chosen list on a separate deposit board. It also
  checks that the returned ID matches the saved card.

- The full rule trigger variable spec now uses the same manifest entry as
  Weddy. All 69 cases passed against WeLite in macOS WebKit, covering trigger
  matching, field help, and variable insertion in localized editors.

## Imported people

- Trello imports retain card membership for mapped people. Chromium and
  macOS WebKit verified the ZIP importer-account option and ZIP and JSON
  mappings that preserve card membership without granting board access. When
  two source people map to the importer, the card lists that account once.

- The full upstream Excel import and board PDF export spec is registered
  in both manifests. Both cases passed against WeLite in macOS WebKit.

- Excel workbook imports offer the same people choices as CSV. The
  preview deduplicates source names across sheets, while each sheet applies
  the chosen mapping before the workbook commits. Workbook placeholders
  retain their display names and receive unique disabled usernames. WebKit
  verifies persisted placeholder names and card references across two sheets
  and confirms that “Make them all me” assigns both sheets’ cards to the
  signed-in account. An invalid mapping on the second sheet leaves both
  boards uncreated, and correcting it allows a successful retry.

- CSV column imports can map owners, members, and assignees to existing
  accounts, use the importer’s account, or keep placeholder users. WebKit
  verifies the mapping form and saved owner and assignee. Changing a column
  or people mode clears the previous mapping preview.

- Focalboard archives accept the existing people mapping choices for card
  creators, comment authors, and person and multi-person properties. The
  WebKit fixture verifies preview and persistence to a mapped account.

## Native board export policy

- The registered board text formats now use the same export policy directly.
  This removes the separate format list from download authorization and
  leaves the format registry as the source for supported text downloads.

- Rules JSON and CSV downloads alias user selectors and rewrite mentions
  while retaining rule titles and action types. Anonymized exports omit
  structured extension fields and clear recipient fields. The linked
  FerretDB HTTP suite verifies both downloads. The WebKit fixture also checks
  the download filenames and consistent aliases across rule fields.

- Card, checklist, list, swimlane, and Scrum planning export controls remain
  available under anonymization. The WebKit fixture downloads a scoped
  swimlane JSON and checks that it contains one swimlane and an aliased user.

- The Rules-page Wrike workflow download applies the same aliases as the
  board menu. The linked FerretDB HTTP suite checks workflow name aliases
  and the global export disable switch. The registered WebKit fixture also checks the signed-in
  Rules-page workflow response and filename.

- Scrum velocity, sprint, and daily reports apply user aliases to sprint
  name mentions. The linked FerretDB HTTP suite checks aliased Excel
  contents and verifies that all three PDF downloads succeed.

- Time report Excel and PDF downloads use aliases for assignees and
  adjustment authors and rewrite card mentions. The linked FerretDB HTTP
  suite checks workbook contents and totals, and the Weddy fixture covers
  the time view download in WebKit.

- Aggregate burnup and burndown Excel and PDF downloads remain available
  with user anonymization enabled. The linked FerretDB HTTP suite checks
  both formats and rejection when all exports are disabled.

- Export all boards applies the instance anonymization policy across its
  serializers and uses generic ZIP entry names when aliases are enabled. The
  linked HTTP suite checks archived JSON, CSV, Jira, Planner, Wrike, Vikunja,
  and combined Excel content. The Weddy fixture covers the menu in WebKit.

- Vikunja ZIP downloads apply user aliases to task creators, assignees,
  comment authors, and mentions. Linked FerretDB HTTP coverage reads the
  archive data, and the Weddy fixture downloads it in WebKit.

- Wrike workbook and workflow downloads in the board export menu share the
  board’s user aliases for card mentions and workflow names. Linked FerretDB
  HTTP coverage checks both files, and the Weddy fixture downloads both in
  WebKit.

- Microsoft Planner, Teamwork.com, Businessmap, and monday.com workbooks
  apply user anonymization. Linked FerretDB HTTP coverage inspects the
  workbook XML for aliased card mentions, and the Weddy fixture covers the
  board menu downloads in WebKit.

- Jira and Taiga JSON downloads anonymize card mentions and exported sprint
  text. The linked FerretDB HTTP suite checks aliases and omission of sprint
  data from title-only downloads. The Weddy fixture covers both menu links in
  WebKit.

- MeisterTask, Notion, Microsoft Lists, and Azure DevOps Boards CSV downloads
  apply user anonymization. Linked FerretDB HTTP coverage verifies aliased
  card mentions, and the Weddy fixture covers the board menu in WebKit.

- TickTick CSV and Tasks.org, OpenProject, and Super Productivity JSON apply
  user anonymization. The linked FerretDB HTTP suite checks aliased card
  mentions, and the Weddy fixture checks the board menu downloads in WebKit.

- Pivotal Tracker, Redmine, and ClickUp CSV downloads apply user anonymization
  and appear in the export menu. The linked FerretDB HTTP suite and the Weddy
  board menu fixture in WebKit verify the anonymized downloads.

- Linear and Quire CSV apply user anonymization and appear in the export
  menu. The linked SQLite HTTP suite verifies an aliased card mention in
  each response.
  The macOS WebKit test downloads both from the anonymized board menu.

- Asana and Zenkit downloads apply user anonymization and appear in the
  board export menu. The linked SQLite HTTP suite verifies an aliased card
  mention in each format.
  The macOS WebKit test downloads both formats from the anonymized menu.

- GitLab JSON anonymizes card text and planning prose and is offered in the
  board export menu. The linked SQLite HTTP suite verifies aliasing in a
  card title and its linked sprint goal.
  The macOS WebKit test downloads GitLab JSON from the anonymized menu.

- GitHub, Gitea, and Forgejo JSON apply user anonymization and appear
  in the board export menu. The linked SQLite HTTP suite verifies an
  aliased card mention in each format.
  The macOS WebKit test downloads each format from the anonymized menu.

- Focalboard downloads apply user anonymization and are offered in the
  board export menu. The linked SQLite HTTP suite verifies an aliased card
  mention in the `.boardarchive` response.
  The macOS WebKit test downloads `board.boardarchive` from the board menu
  with user anonymization enabled.

- Nextcloud Deck JSON applies user anonymization and is offered in the board
  export menu. The linked SQLite HTTP suite verifies an aliased card mention.
  The macOS WebKit test downloads Deck JSON from the anonymized menu.

- Trello ZIP applies the board anonymizer and is offered in the export menu.
  The linked SQLite HTTP suite verifies an aliased card mention inside
  the archive’s `board.json`.
  The macOS WebKit test downloads Trello JSON and `trello.zip` from the
  board menu with user anonymization enabled.

- Trello JSON applies user anonymization and is offered in the board export
  menu. The linked SQLite HTTP suite verifies an aliased card mention.

- Kanboard JSON applies user anonymization and is offered in the board
  export menu. The linked SQLite HTTP suite verifies an aliased card mention.
  The macOS WebKit test downloads Kanboard JSON from the anonymized menu.

- Nullboard and Kanri downloads apply user anonymization and appear in
  the board export menu. The linked SQLite HTTP suite verifies aliased
  card text in both formats.
  The macOS WebKit test downloads both formats from the anonymized menu.

- Anonymized exports remove OpenProject principal links from dropdown
  options and retain version links. The checked Pascal fixture verifies both.

- Todoist CSV applies user anonymization and is offered in the board export
  menu. The linked SQLite HTTP suite verifies an aliased card mention.
  The macOS WebKit test downloads Todoist CSV from the anonymized menu.

- The board anonymizer rewrites mentions in exported subtask titles and
  descriptions. The checked Pascal fixture verifies the alias and preserves
  the parent card ID.
  The live linked SQLite HTTP suite also verifies both fields in a scoped
  JSON download.
  Whole-board JSON also aliases mentions in subtask comments while preserving
  the author ID and leaving the stored comment unchanged.
  The checked fixture also verifies that exported subtasks drop imported
  people values and sync metadata while retaining ordinary custom fields.
  The live linked SQLite suite also verifies that a scoped JSON download
  omits a subtask’s imported Jira assignee and leaves its stored value intact.

- todo.txt and Taskwarrior downloads apply the board anonymizer and appear
  in the export menu. The linked SQLite HTTP suite verified aliased card
  text in both responses.
  The macOS WebKit test downloads both formats from the board menu with
  anonymization enabled.

- The iCalendar endpoint anonymizes card titles and descriptions using the
  board export aliases. The full linked SQLite HTTP suite verified an
  aliased due-date event summary.
  The macOS WebKit test downloads `board.ics` from the board menu with
  anonymization enabled.

- Org mode and Obsidian Kanban exports use the board anonymizer and are
  available in the export menu. The linked SQLite HTTP suite verified
  aliased card text in both formats.
  The macOS WebKit test downloads `board.org` and the Obsidian `board.md`
  directly from the anonymized board menu.

- OPML and Leo downloads apply user anonymization and appear in the export
  menu. The linked SQLite HTTP suite verified aliased mentions in both
  outline formats.
  The macOS WebKit test downloads both files from the export menu with
  anonymization enabled.

- Native PDF uses the board anonymizer and is available in the export menu.
  The linked SQLite suite verified the PDF response, and macOS WebKit
  downloaded `board.pdf` from the menu with anonymization enabled.
  A second linked SQLite run used macOS PDFKit to verify the aliased
  card text in the generated PDF.

- Native Excel download endpoints apply user anonymization. The linked
  SQLite HTTP suite inspects the workbook XML and verifies aliased card
  mentions. The macOS WebKit test downloads `board.xlsx` from the board
  menu with anonymization enabled.

- Board Markdown downloads apply user anonymization and are offered in
  the export menu. The linked SQLite HTTP suite verified aliased mentions
  in the Markdown response.
  The macOS WebKit regression also downloads `board.md` from the board
  menu with anonymization enabled.

- CSV and TSV apply the board export anonymizer. The linked SQLite HTTP
  suite verified that both delimiters return card text with user aliases.
  Both formats are available in the anonymized board menu, and the macOS
  WebKit regression downloads TSV directly from that menu.

- With user anonymization enabled, the HTML5 board menu offers native
  JSON and ZIP downloads. The existing macOS WebKit board-menu test
  still passes for both JSON attachment modes.
  A dedicated WebKit test also verifies the anonymized JSON download and
  the formats shown when anonymization is enabled.

- Native WeKan ZIP downloads use the same user anonymization policy as
  board JSON. The linked SQLite HTTP suite verifies anonymized card and
  Scrum prose inside `wekan.json` in a scoped ZIP download.

- The full linked SQLite HTTP suite verifies an anonymized native JSON
  export scoped to one card and selected field groups, including card and
  Scrum prose, exported user aliases, and unchanged stored data.

- The linked SQLite shared HTTP suite verifies that disabling all exports
  returns HTTP 403 with no exported users, including when anonymization is
  enabled. The same restriction is verified for native ZIP and browser
  JSON downloads.

- Native board JSON now supports user anonymization. The shared macOS
  WebKit regression verifies Scrum prose with anonymization on and off,
  preserved planning IDs, and unchanged stored Scrum settings.

## Scrum team settings

- The shared case passed three times on both apps in macOS WebKit. It
  verifies accountabilities, working days, validation, undo and redo, and
  rejection of settings changes by ordinary board members.

## Scrum Definition of Ready

- Board administrators can save a Definition of Ready, and Scrum views show
  it when set. The shared macOS WebKit case verifies persistence, rendering,
  and rejection of a non-text value.

## Custom field activity

- Checkbox activity stores Boolean values. Repeating the same checkbox
  choice adds no duplicate activity, and removing a valued field records
  an unset. The shared macOS WebKit regression passed.

## Localized History coverage

- The remaining 140 localized History cases passed on both apps in macOS
  WebKit. Both manifests now include every locale in the spec.

## Swedish and German History coverage

- The shared macOS WebKit cases passed on WeLite and Weddy, covering time
  corrections, move reasons, retained activity, and report authors.

## HTML5 Markdown rendering

- The Pascal viewer displays raw HTML as text and renders Markdown syntax.
  The 23-case renderer test passed, including raw HTML escaping and the
  plain-link and source-view options.

## Browser defaults for HTML4 and HTML5

- HTML5 accepts the `meteor_login_token` cookie. HTML4 supports session
  tokens in form navigation with cookies disabled. The embedded HTTP suite
  exercised both paths on linked and CLI SQLite.

- A signed-in view choice is stored in the `welite-ui` cookie. The linked and
  CLI SQLite HTTP tests verify that the same login uses the browser default
  when the preference cookie is absent.

- The view-selection test verifies the exact cutoffs for HTML5: Chromium 90,
  Firefox 90, and Safari 14. It also checks HTML4 for the preceding versions,
  unknown browsers, and Pale Moon even when it reports a modern Firefox version.

## Embedded HTML5 dependencies

- WeLite embeds Unpoly JavaScript and CSS and interact.js. The macOS linked and CLI
  SQLite tests verified that a copied binary serves all three files byte for
  byte with no external public directory.

## Webhook destination validation on macOS

- WeLite uses the system resolver on macOS to validate webhook destinations.
  The resolver test accepts public IPv4 and IPv6 destinations and rejects
  loopback addresses.
- The full `tests/shrhttp.py` suite passed on macOS with linked SQLite and
  the companion FerretDB binary. It verified the explicit ObjectId list
  export, typed relationship scope, and cookie-free HTML4 webhook forms.
- The shared HTTP fixture allows up to 60 seconds by default for CLI SQLite
  requests. The macOS retry passed the card date update that exceeded the
  original 10-second deadline.

## Activity labels

- Card and board sidebar activity show added and removed labels using
  the card badge palette. The shared label badge test passed in macOS WebKit.

## WIP limit groups

- Enabled WIP group badges show the total active cards across member lists
  and highlight counts above the limit. The shared archive and disabled-group
  case passed in macOS WebKit on both apps.

- The shared macOS WebKit case verifies creating, editing, and removing
  WIP groups, alongside validation and administrator access checks.

- All five shared cases passed in macOS WebKit, covering mouse and keyboard
  selection, saved edits, validation, and the Southern Sotho, Haitian Creole,
  and Malagasy dialogs.

## Card Settings

- The shared Card Settings test verifies the exact section order with
  every field enabled and active vote and poker sections. All 11 section
  order cases passed in macOS WebKit on both apps, including the inline
  menu with the other sections folded.

- The shared minicard comment layout case passed on both apps in macOS
  WebKit with seven assignees and an unclipped comment preview.

- The four minicard completion and avatar upload settings cases passed on
  both apps in macOS WebKit. Both manifests register the full spec.

- All three browser cases for showing fields on either side of a card
  passed in macOS WebKit. Both apps use the same full spec registration.

## History access

- List-deletion undo coverage uses the same full browser spec registration
  as Weddy, with the duplicate individual selectors removed.

- All six registered History read-scope cases passed in macOS WebKit.
  They cover search and paging, membership changes, and restore access for
  currently assigned cards. The suite is now registered in both apps.

## Rules History

- The Rules menu opens board History filtered to rule changes. The shared
  rule lifecycle and snapshot restore case passed in macOS WebKit on both apps.

## Scrum History

- WeLite and Weddy now register the full Scrum History spec. All 14 cases
  passed in macOS WebKit on both apps.

- Weddy and WeLite acknowledge each other’s Scrum completion receipts on
  the same SQLite store. The WebKit test covers a release and a dated review
  event in both directions. WeLite also recognizes its earlier row hashes.

- Scrum History stores nested creation and deletion timestamps as BSON
  dates, matching the protected row hash. The shared-store WebKit test
  verified that Weddy acknowledges a release redo completed by WeLite.

- Shared macOS WebKit coverage verifies that retrying a completed Scrum
  release or dated event redo clears the pending operation without changing
  the restored record or adding another history row.

- Scrum planning receipt hashes preserve BSON dates inside planning records.
  The shared review-event case matched JavaScript BSON encoding with
  millisecond precision on both apps in macOS WebKit.

- Undo and redo for planning imported into an existing board write a
  completion receipt and a deterministic history row in the same transaction
  as the changes. All seven shared WebKit cases passed on both apps.

- Sprint-close undo and redo save completion receipts with the revisions
  of the sprint and affected cards. The shared case passed on both apps,
  and all 14 registered Scrum History cases passed in WeLite.

- Single-record planning undo and redo save completion receipts with the
  record revision and incarnation. Release and event creation passed in the
  shared macOS WebKit case on both apps.

- Initial undo and redo of Scrum board settings, list metadata, and swimlane
  metadata now save completion receipts in the same transaction. The shared
  macOS WebKit case passed on both backends.

- With shared storage, single-card Scrum metadata undo and redo write a
  completion receipt in the same transaction as the edit and timeline row.
  The shared regression passed on both apps in macOS WebKit.

- Scrum recovery receipt plan hashes and checksums match JavaScript BSON
  encoding in the shared macOS WebKit case. Both backends accepted the
  independently recomputed checksum on retry.

- Recovery of a finalized Scrum undo stores and validates its completion
  receipt in the same transaction that clears the pending operation. The
  shared macOS WebKit regression passed on Weddy and WeLite.

- Scrum undo and redo write deterministic restore rows in the same SQLite
  transaction as the mutations. The shared undo-finalization case passed in
  macOS WebKit. It rejects a damaged timeline row or missing undo timestamp,
  then acknowledges the repaired checkpoint without replaying the undo.

## Live board verification

- The import-switch browser test verifies the Admin Panel / Settings /
  Security header and import enforcement in macOS WebKit on both apps.

- Password length, Security Report, and Recovery show their Admin Panel /
  Problems paths in the header. All three browser cases passed in macOS
  WebKit on both apps, including HTTP 404 responses without those headers
  for signed-in non-administrators.

- The shared date settings browser test verifies global, board, and
  member overrides in macOS WebKit on both apps. It also verifies the
  Admin Panel / Settings / Appearance header. The card closes before
  opening the board sidebar and reopens for the final date heading check.

- Render configured sign-in and board-header logos. The shared macOS
  WebKit test verifies that custom raster logos appear without requesting
  the stock assets. The configured sign-in logo remains visible after a
  failed login. The same test verifies that saving Hide Logo hides and
  restores the header image without changing its configured URL.

- Linked String Template tests verify that board and card-detail HTML
  omit private placement names and IDs while leaving the source tokens
  unresolved after refresh. The case passed in macOS WebKit on both apps.

- Shared Admin Panel settings updates use one guarded SQLite transaction
  and reject a stale snapshot. The transaction audit and the Trello
  import-switch browser test passed.

- The linked SQLite HTTP view checks cover String Template context, URL
  encoding, and Regex replacement in the rendered card views.

- The native HTTP regression verifies that a read-only Worker sees the
  due date on the minicard without an edit control.

- The native HTTP regression now checks both board and linked-context
  signatures. Either stale signature triggers an immediate refresh, and
  matching signatures produce no immediate change event. The live update
  check verifies the write result and reports a closed stream or timeout
  instead of waiting indefinitely. The CLI SQLite HTTP view checks passed.

## Shared board transfer verification

- Wrike workbooks export blocking relationships as finish-to-start
  dependencies using the workbook task keys. The shared macOS WebKit test
  verifies deduplication and field selection in single-board and ZIP exports.
  A shared browser round trip verifies that the selected link reconnects the
  imported cards in the correct direction.

- Shared macOS WebKit coverage verifies dates and people field selection
  in Planner, Wrike, Teamwork.com, Businessmap, and monday.com workbooks.
  It also checks descriptions in all five formats and labels in Planner,
  Teamwork.com, Businessmap, and monday.com. Planner checklist items and
  completion counts, and Businessmap comments, are included only when
  selected. All checks cover individual exports and All Boards ZIPs.

- The Trello import page offers current-user, placeholder, and existing
  account mapping choices. JSON and ZIP browser cases passed in macOS
  WebKit on both apps, including the existing explicit-mapping cases.

- The Trello JSON import API honors current-user and placeholder people
  modes, including when a source username matches an existing account.
  The shared API case passed on Weddy and WeLite.

- Kanboard imports map named owners and numeric-only owner IDs to existing
  accounts and preserve unmapped comment authors as disabled placeholders. The shared macOS
  WebKit case passed on Weddy and WeLite.

- Zenkit flat and API JSON imports map assignees to existing accounts or
  preserve them as disabled placeholders. Both cases passed in macOS
  WebKit on Weddy and WeLite.

- Pivotal Tracker, Redmine, and Quire CSV imports map owners and assignees
  to existing accounts or preserve them as disabled placeholders. All
  three cases passed in macOS WebKit on Weddy and WeLite.

- Notion CSV and ZIP uploads map assignees to existing accounts or
  preserve them as disabled placeholders. Both cases passed in macOS
  WebKit on Weddy and WeLite.

- Vikunja JSON and ZIP uploads map assignees to existing accounts or
  preserve them as disabled placeholders. Both cases passed in macOS
  WebKit on Weddy and WeLite.

- Businessmap workbook uploads preserve owners and co-owners on the
  same card, mapping selected names to accounts and retaining unmapped
  names as disabled placeholders. The macOS WebKit case passed on both apps.

- Wrike workbook uploads preserve multiple assignees on one task,
  mapping selected names to accounts and retaining unmapped people as
  disabled placeholders. The shared case passed in macOS WebKit on both apps.

- monday.com and Teamwork workbook uploads map assignees to existing
  accounts or preserve them as disabled placeholders. Both cases passed
  in macOS WebKit on Weddy and WeLite.

- Microsoft Planner workbook uploads map assignees to existing accounts
  or preserve them as disabled placeholders. The shared macOS WebKit
  case passed on Weddy and WeLite.

- Microsoft Lists and Azure DevOps Boards CSV uploads map assignees to
  existing accounts or preserve them as disabled placeholders. Both cases
  passed in macOS WebKit on Weddy and WeLite.

- Todoist and MeisterTask CSV imports map responsible people and
  assignees to existing accounts or preserve them as disabled
  placeholders. Both cases passed in macOS WebKit on Weddy and WeLite.

- Linear CSV imports map the Assignee column to existing accounts or
  preserve unmapped names as disabled placeholders. The shared macOS
  WebKit case passed on Weddy and WeLite.

- Taiga project imports map primary and additional assignees to existing
  accounts or preserve them as disabled placeholders. The shared macOS
  WebKit case passed on Weddy and WeLite.

- OpenProject imports map assignees and responsible people to existing
  accounts or preserve them as disabled placeholders. The shared macOS
  WebKit case passed on Weddy and WeLite.

- Plane CSV, ZIP, and Excel upload cases passed in macOS WebKit on both
  apps. Excel reads the export’s comma-separated assignee names, and all
  three cases verify existing accounts and disabled placeholders.

- The Plane CSV upload case verifies people mapping from JSON-list cells:
  one assignee maps to an existing account and the other becomes a disabled
  placeholder. It passed on both apps in macOS WebKit.

- Plane JSON imports map assignees to existing accounts or preserve them
  as disabled placeholders. The shared case passed in macOS WebKit on
  Weddy and WeLite.

- Jira issue import maps assignees to existing accounts or disabled
  placeholders while respecting the Scrum settings selection. The shared
  macOS WebKit case passed on both apps.

- Nextcloud Deck imports can map assignees to existing users or preserve
  them as disabled placeholders. The shared case passed in macOS WebKit
  on both apps.

- Asana imports retain task assignees. The shared macOS WebKit case passed
  on both apps, mapping one assignee to an existing account and keeping
  another as a disabled placeholder.

- Gitea and Forgejo issue imports support existing-user mapping and disabled
  placeholders. The GitHub, Gitea, and Forgejo cases passed in macOS WebKit
  on both apps.

- GitHub issue import preserves assignees and offers people mapping. The
  shared existing-account and placeholder case passed in macOS WebKit on
  Weddy and WeLite.

- The GitLab people mapping case passed in macOS WebKit on both apps. It
  keeps the selected existing assignee and creates a disabled placeholder
  for the unmapped assignee in the same issue.

- GitLab assignees can be imported as the current user without creating
  placeholders. The shared regression passed on both apps in macOS WebKit.

- The shared ClickUp mapping case verifies an existing account and an
  unmapped placeholder in the same import. It passed on Weddy and WeLite
  in macOS WebKit.

- ClickUp CSV import previews the people in the file and accepts existing
  usernames, with placeholders for unmapped people. All three registered
  ClickUp people-import cases passed in macOS WebKit.

- ClickUp CSV can preserve imported assignees as disabled placeholder
  accounts with inactive board memberships. Both registered ClickUp people
  cases passed in macOS WebKit.

- ClickUp CSV import can assign imported people to the importing user. The
  shared English macOS WebKit case passed without creating placeholders.

- The board menu downloads complete JSON in both attachment modes. The
  shared regression passed on fresh Weddy and WeLite builds in macOS WebKit.

- All eight [registered GitLab Scrum transfer cases](https://github.com/wekan/welite/commit/8cda1a61b6dd17e780dca0f7f879f4509c5b4a03)
  passed in macOS WebKit on fresh Weddy and WeLite builds. The suite covers
  round-trip planning data, import warnings, and opting out of Scrum settings.

- Shared macOS WebKit coverage verifies that GitLab imports name untitled
  iterations from their date range and report skipped untitled milestones.

- Shared macOS WebKit coverage verifies GitLab milestone warnings. Closed
  milestones become released without an invented release date, and milestones
  with missing state become planned.

- GitLab imports report invalid and reversed planning dates and preserve the
  affected records. A malformed milestone due date is omitted from the card
  as well. The shared regression passed in macOS WebKit on both apps.

- GitLab imports report missing and unknown iteration states. An iteration
  with no state becomes planned, and an unrecognized state is skipped.
  The shared case passed in macOS WebKit on both apps.

- A shared macOS WebKit test verifies that current GitLab iterations
  without a commitment snapshot import as planned, retain their card
  assignments, and show a warning.

- GitLab issue labels that match generated milestone or iteration labels
  appear once on the imported card. The shared macOS WebKit import suite
  passed on both apps.

- Jira imports retain the reporter in Requested By, including reporters
  identified only by account ID. The importer remains the card author,
  matching WeKan. The three shared Jira cases passed in macOS WebKit.

- The shared Jira download case passed in macOS WebKit. It verifies
  that selecting Scrum includes mapped issue metadata and releases.

- The shared Taiga export case passed in macOS WebKit on fresh builds.
  It verifies that typed custom attributes appear only when selected.

- Jira imports can omit Scrum planning using the Scrum settings checkbox.
  With planning included, issue types and list categories survive native
  and Jira round trips. All six shared Jira and GitLab Scrum import cases
  passed in Chromium and macOS WebKit on fresh builds.

- The shared Jira status-name case passed in macOS WebKit. It verifies
  that names such as `constructor` and `__proto__` retain their lists,
  Scrum categories, and valid card dependencies.

- Jira imports return `invalid-jira-scrum` for invalid issue types or
  conflicting categories before board creation. The shared macOS WebKit
  regression passed on both apps.

- GitLab imports can omit Scrum planning with the Scrum settings checkbox.
  Milestone and iteration labels are retained. All three shared GitLab
  import cases passed in macOS WebKit.

- GitLab imports map planned iterations and milestones to Scrum sprints
  and releases, including card assignments, dates, and provenance. The
  shared WebKit case verifies export and reimport into a new board. Closed
  iterations without snapshots are reported and skipped while milestones
  still import.

- Two shared WebKit cases passed for Jira issue field selection and GitLab
  iteration and milestone export.

- Four shared Trello and Taiga cases passed in macOS WebKit on both apps,
  covering typed export fields, same-named attachments in distinct boards,
  and valid and invalid Taiga imports.

## Card History verification

- Shared WebKit runs passed the REST check for deadline and list History
  and the check that position restoration stays within the card’s board.

- Six shared History access tests passed in macOS WebKit on both apps,
  covering filtering before search and paging, restoration scope, and
  access changes after revocation or a card move.

- Eleven shared rules and checklist-text History cases passed in macOS
  WebKit on both apps. The cases verify permission and conflict checks,
  attributed compound operations, and replay without overwriting shared
  rule components.

- Six shared date and time History cases passed in macOS WebKit on both
  apps, covering BSON date restoration, fractional spent time, move
  reasons, and precise or retained activity records.

- Three shared archive History cases passed in macOS WebKit on both apps,
  including card archive restoration in either direction and replay of a
  template-list archive with all its cards as one operation.

- Eight shared History cases passed in macOS WebKit on both apps. They
  cover restoration of container titles and colors, card colors and
  custom fields, and WIP limits changed through REST or board methods.

- On Unix, a client disconnect during a response now returns a socket
  error instead of terminating the HTTP server. The ten checklist and
  comment History cases pass in macOS WebKit, including the checklist
  completion case that previously disconnected the server.

- All 19 shared card History cases passed in one macOS WebKit run on
  a fresh build. They cover attachment bytes, card labels and assignments,
  checklist visibility, completion and titles, and comment restoration,
  undo, and redo.

## Shared Scrum browser verification

- All six snapshot limit and sprint-close recovery cases passed in
  Chromium. The 10,001-card case passed with one worker after timing out
  during initial navigation in the parallel run.

- Four shared macOS WebKit cases passed for Scrum planning menus,
  closed snapshots, Excel and PDF reporting, independent field visibility,
  and release and event editing.

- Four shared Chromium cases passed for interrupted import recovery,
  pending checkpoint guards, and mixed-sprint replay with daily observations.

- Undo and redo handle Scrum transfer batches containing several sprints.
  Five shared macOS WebKit cases passed, including mixed sprint states
  with daily observations, incompatible redo rejection, and sprint close replay. A
  subsequent run passed all 13 registered History and daily replay cases,
  including interrupted sprint-close redo.

- Shared macOS WebKit tests verify scoped Scrum snapshots in JSON and ZIP
  exports and stored snapshot rows in velocity and sprint report exports.

- Cross-board moves keep cards in the moved swimlane when they use a
  board-wide list. The copied list keeps its Scrum category and revision,
  and the source list stays in place. The regression and four companion
  list and swimlane move cases passed in macOS WebKit. The native HTTP
  suite passed in full on linked and CLI SQLite, including placement
  and metadata checks. The linked SQLite run also covers legacy categories
  stored directly on the list alongside metadata saved through the
  normal Scrum method.

- All 33 shared Scrum configuration and release assignment cases passed
  in one macOS WebKit run after the swimlane move fix. The selection covers
  sprint lifecycle, backlog ranks, and planning transfer.

- Five shared Scrum reporting cases passed in macOS WebKit on both apps.
  They verify assigned-card scope, measured gaps, stale responses,
  history window truncation, and incomplete Sprint Report history.

- Three shared Scrum import recovery cases passed in macOS WebKit on both
  apps. They cover resuming from the Scrum view and blocking Scrum writes,
  History, and exports while a private checkpoint is pending.

- Seven shared Scrum copy and move cases passed in macOS WebKit on both
  apps, covering board metadata remapping, card and subtask planning scope,
  and Scrum categories on list and swimlane copies and moves.

- Ten native Scrum transfer cases passed in macOS WebKit on both apps.
  They verify export access and field selection, round-trip snapshot
  outcomes with new IDs, and repeat-safe imports into existing boards
  in seven locales.

- Six cases passed in macOS WebKit on fresh Weddy and WeLite builds.
  They verify backlog paging in Southern Sotho, English, and Hawaiian,
  multiple release assignment and undo, and read-only Scrum access.

## Portable String Template repetition

- Preserve the last participating capture when a later enclosing
  iteration skips a compact greedy group such as `(a+)*` or
  `(a+){0,1000}`.

- Match lazy outer repeats such as `(a+)+?` and `(a+){1,1000}?`
  compactly. The first required greedy iteration can supply the capture
  even when a suffix forces backtracking. Lazy ranges starting at zero, such
  as `(a+)*?`, try skipping the capture first and use one greedy iteration
  when the suffix needs it.

- Bound finite consuming repeat expansion by the subject’s Unicode scalar
  length. A short subject can now match a group such as `(a+\d){1,1000}`
  with greedy or lazy ordering and capture substitution. An optional group
  can also skip a repeat whose required count exceeds the subject length.

- Match greedy nested repeats such as `(a+)+` and `(a+)*` with a
  single unbounded atom. This supports long runs while preserving the
  outer capture when a suffix forces backtracking. Greedy finite ranges
  with a minimum of zero or one also support this path, including
  `(a+){1,1000}`. Noncapturing groups
  such as `(?:a+){200,}` also enforce their minimum without expanding
  the group into copies.

- Match large finite ranges of a greedy nullable atom in a
  noncapturing group, such as `(?:a?){200,300}`. The portable matcher
  enforces the maximum and allows empty iterations without copying the
  body for every repetition.

- Match exact counts of greedy noncapturing single-atom groups,
  including `(?:a{2,3}){200}`, while enforcing both ends of the
  resulting width range. Exact noncapturing repeats of lazy atoms,
  such as `(?:a+?){200}`, preserve the shortest-first match order.
  Lazy noncapturing ranges such as `(?:a+?){200,}?` also keep this
  order when the inner lazy atom can match empty text or has a minimum
  of one. Global replacement still advances after empty matches.

- Match greedy noncapturing ranges such as `(?:a{2,3}){200,300}`
  without expanding each iteration when the possible widths form a
  continuous interval. When widths have gaps, preserve the original
  iteration boundaries.

- Match unbounded greedy noncapturing repeats of a nullable atom, including
  `(?:a?){200,}`. Global replacement advances after empty matches.

## REST custom field deletion verification

- The native Admin HTTP suite passes, including deletion of stale field
  activity, retention of the named deletion event and sibling activity,
  and rollback on a definition write failure. Focused live FerretDB runs
  pass with linked and CLI SQLite, including multi-board definition changes.
- Run these checks and the shared JSON null round trip on both SQLite
  backends with `WELITE_SHARED_CUSTOM_FIELD_LIFECYCLE=1` using the
  existing `tests/shrhttp.py` harness.

## REST custom field clear verification

- The HTTP suite verifies that explicit JSON null clears a native custom
  field value to SQL NULL and that native card GET returns an empty string
  for the cleared value. Missing and malformed request values remain errors.
  Focused live FerretDB checks verify BSON null and JSON null on read with
  linked and CLI SQLite. The macOS CLI run uses Homebrew SQLite with the
  WeLite extension.

## REST card field history verification

- The API scope suite checks the field-history handler's delegated guard
  and verifies that a cross-board request fails without changing storage.
- The shared REST spec for #6971 passes with CLI SQLite on macOS. It
  checks deadline and list history values, pagination, invalid fields,
  and access checks for unsigned and non-member requests.
- The shared REST regression verifies signed six-digit years in end date
  history with linked SQLite.

## Admin People error pages

- Missing account targets on People update forms retain HTTP 404 and use
  the viewer's localized page frame. HTTP checks cover Finnish and Arabic
  on both People form routes.

## Authentication catalog reconciliation

- Verified that 29 sign-in, registration and enrollment keys match WeKan's
  canonical English catalog and that the Finnish and Arabic copies match for
  those keys. Remaining locale coverage stays in the TODO.
- Verified that all 13 enrollment and registration captions referenced by the
  HTTP workflow have non-English values in all 231 non-English catalog files.
  The caption check also preserves the English placeholder inventories.
  The full canonical catalog audit passed for 591,674 text entries.

## Portable String Templates

- Unbounded repeats of consuming variable-width groups can match when
  the subject bounds the expansion within the existing atom budget. Checked
  tests cover greedy and lazy captures, optional wrappers and fallback. Multibyte
  subjects use Unicode scalar counts for this bound.
- Greedy and lazy finite ranges can repeat a group with a single greedy
  nullable atom. Greedy ranges preserve the final empty capture when the
  last iteration consumes no text. Checked tests also cover nested numbered and named
  captures with PCRE2 disabled.
- Finite ranges also handle a body made of one optional fixed-width group.
  A final empty outer capture retains the previous successful inner capture.
- Fixed-width nested groups with exact counts can expand inside unbounded
  repeats while preserving last-iteration captures at each nesting level.
- Exact counts on single-width atoms can form fixed-width groups inside
  unbounded repeats. Captures retain the last iteration, and compact matching
  stays available for patterns whose expansion exceeds the atom budget.
- Zero-count atoms and groups preserve fixed width inside unbounded
  repeats. Skipped captures expand to empty text.
- Exact-one quantifiers on atoms and nested groups preserve fixed width
  inside unbounded repeats and retain inner and outer captures.
- Optional groups, zero-minimum ranges and stars around assertion-only
  search-start groups allow matching to continue after a prefix or separator.
- Finite repeat ranges can contain nested optional assertions that only
  match empty text. The surrounding match resumes at the same position.
- A zero-count group can contain a search-start assertion. The portable
  matcher skips its captures and searches the rest of the subject normally.
- A group repeated exactly once keeps its search-start assertion and any
  captures, including when the group consumes text.
- Bounded and unbounded search-start groups that must consume text can
  repeat when their minimum is one. The assertion limits them to one match
  per search position while retaining the iteration’s captures.
- A consuming search-start group with a minimum above one cannot match.
  An enclosing optional group can skip it and leave its captures empty.

## Shared browser coverage baseline

- Shared macOS WebKit coverage verifies capture substitution for optional
  variable-width groups, including capture retention across nested exact repeats.

- Shared macOS WebKit coverage verifies that skipping a zero-count group
  preserves the numbering of subsequent captures in both card views.

- Shared Chromium and macOS WebKit coverage verifies that skipped greedy iterations
  preserve earlier captures and that global matches reset capture state.

- Shared Chromium and macOS WebKit coverage verifies long nested repeat captures in
  minicards and open card details, including suffix backtracking.

- Select one browser for the HTML5 test runner with
  `WEKAN_PLAYWRIGHT_PROJECT`. A focused macOS WebKit run verified that
  this works with the all-browsers flag unset.

- Shared Chromium and macOS WebKit coverage verifies mixed repeat captures,
  quantified hexadecimal escapes, last-iteration captures, repeated
  multi-atom groups, word boundaries in mixed repeats, and exact counts of
  variable-width groups in both card views.

- Shared Chromium and macOS WebKit coverage verifies greedy and lazy unbounded repeats
  of consuming variable-width groups in both card views.
- Shared Chromium and macOS WebKit coverage verifies that finite repeats retain
  the last successful inner capture of an optional fixed-width group. The same
  browsers verify unbounded repeats containing zero-count, exact-one,
  exact-count, and nested exact-count captures in both card views.
- Shared Chromium and macOS WebKit coverage verifies nested numbered and named captures
  in finite nullable repeat ranges in both card views.
- Shared Chromium and macOS WebKit coverage verifies greedy and lazy finite repeat ranges
  over single-atom nullable groups in both card views.
- Both test manifests contain the same 79 String Template selections. All 145
  resulting browser cases passed in macOS WebKit on fresh builds of both apps. A later
  shared Chromium and macOS WebKit case verifies greedy and lazy range limits of 1,000 in both card views.
  The remaining upstream client-store assertion is tracked in the TODO.
- Readable source String Template field renames refresh linked minicards
  and open card details across boards in Chromium and macOS WebKit on both backends.
- Readable source String Template format and value edits refresh linked minicards and
  open card details across boards. Chromium verifies the change on both backends.
- Shared Chromium and macOS WebKit coverage verifies live removal of readable
  linked String Template context when source access is revoked.
- Linked String Templates retain unresolved list and swimlane placeholders
  after live refresh when the source placement is missing. The shared
  case passes in Chromium and macOS WebKit on both backends. Both browsers
  verifies placeholders when placement IDs belong to another board and
  checks that the refreshed HTML omits private placement titles.
- Readable linked-card title changes refresh minicards and open card details
  on another board. The shared case passes in Chromium and macOS WebKit. WeLite
  tracks source changes separately from local page writes so it can refresh
  even when the most recent local write came from the viewing page.
- Linked card details show readable source String Templates without source
  edit controls. Chromium verifies both card views on Weddy and WeLite.
- WeLite refreshes String Template context on minicards and open card
  details after direct database edits to titles, card placement and template
  format. The upstream case passes in Chromium and macOS WebKit on both apps.
- Shared Chromium coverage verifies nested exact-count group captures inside
  unbounded repeats in minicards and open card details.
- Shared Chromium coverage verifies last-iteration captures from fixed-width
  groups containing exact-count atoms in minicards and open card details.
- Shared Chromium coverage verifies skipped zero-count captures inside
  unbounded String Template repeats in minicards and open card details.
- Shared Chromium coverage verifies exact-one captures inside unbounded
  String Template repeats in minicards and open card details.
- Shared Chromium and macOS WebKit coverage verifies capture substitution after repeated
  zero-width word boundaries in minicards and open card details.
- Shared Chromium and macOS WebKit coverage verifies named String Template replacement on
  minicards and in open card details, including optional and unknown names.
- Fresh Weddy and WeLite builds passed all 41 shared String Template regex
  cases in WebKit on macOS, covering minicards and open card details.
  Both backends also passed four later cases covering nested exact captures,
  finite variable-width ranges, repeated empty groups and grouped line anchors.
  Both backends passed six further macOS WebKit cases covering assertion
  repeats, zero-count atoms, quoted text, empty quotes and octal ranges.
  Four more macOS WebKit cases passed on both backends, covering POSIX
  classes, literal opening and closing brackets, and escaped punctuation.
  Five newer cases passed on both backends in macOS WebKit, covering
  zero-padded escapes, case-folded Unicode captures and ranges, and Unicode
  category and ASCII property captures.
- On macOS, WebKit passes all 62 shared Scrum History checkpoint recovery
  cases on both backends, including all 15 language variants.
- Shared Chromium coverage verifies that both backends refuse rollback of
  estimate settings during an active sprint and preserve the checkpoint.
- Roll back board Scrum settings in stopped History checkpoints. Shared
  Chromium coverage verifies restoration of the product goal and revision
  while preserving a later board title edit.
- Keep claimed Scrum History checkpoints visible while hiding competing
  rollback and discard controls. Shared Chromium coverage verifies the
  notice, method responses, and preserved records on both backends.
- Identify stopped Scrum History checkpoints without an operation ID by
  their History row ID. Shared Chromium coverage verifies administrator
  inspection and rollback on both backends.
- Show the translated recovery hint to board administrators when Scrum
  History rollback is available. The shared English and Malagasy Chromium
  cases verify the hint.
- Board administrators can inspect stopped Scrum History checkpoints via
  the method API. It reports available recovery actions and counts for
  checkpoints eligible for rollback. Shared Chromium coverage verifies
  the report for a stopped undo.
- Rollback can remove planning records created by a stopped Scrum History
  operation in shared SQLite. WeLite checks their revisions and refuses
  removal when another record references them. Chromium verifies removal
  of unreferenced releases, sprints, and events on both backends.
  Shared Chromium coverage verifies that rollback leaves a referenced
  release or sprint and its checkpoint intact on both backends.
- Rollback can recreate planning records deleted by a stopped Scrum
  History operation in shared SQLite. Chromium verifies recreation of
  releases, sprints, and events with their original revisions and BSON
  creation dates on both backends.
- Stopped Scrum History checkpoints can roll back edits to existing sprint,
  release, and event records in shared SQLite. Chromium verifies restored
  values and revisions for all three record types on both backends.
  Event rollback also restores its BSON start date with millisecond precision.
- Stopped Scrum History checkpoints can roll back list and swimlane
  metadata in shared SQLite. Chromium verifies that both rollbacks
  preserve later title edits on Weddy and WeLite.
- Board administrators can roll back stopped Scrum History checkpoints
  for card metadata in shared SQLite. Rollback checks the recorded
  revisions and saves card changes, checkpoint removal, and the recovery
  event together. The 15 localized Chromium rollback cases passed.
- Board administrators can discard stopped Scrum History checkpoints in
  the shared SQLite store and preserve current board records. Confirmation
  is localized and the discard writes a recovery event in the same
  transaction. All 15 shared Chromium discard cases pass.
- Show a Scrum History recovery notice to board members when a checkpoint
  stops. Chromium verifies the translated notice and the member recovery
  restrictions in all 15 shared language cases.
- Chromium verifies that restoring a board History row cannot move a card
  from another board into the current board.
- Verify greedy and lazy bounded String Template repetition in minicards
  and open card details through the shared Chromium suite.
- On 2026-11-26 the manifests shared 62 lines. Weddy had 405 additional
  lines, and WeLite had three. Later that day WeLite passed another 137
  Weddy candidates, mostly REST API coverage, and spec 14’s vote, Planning
  Poker and watch cases.
- On 2026-11-27, 101 of the 298 remaining Weddy candidates passed reliably in
  WeLite. They included REST API, viewport, RTL, stability and notification
  cases, plus Archive restore at a hard WIP limit.

## REST card history

- Read a card's due-date, start-date, end-date or list changes through REST.
  The endpoint paginates changes and skips list moves across boards.

## HTML5 mobile board navigation
- Keep opened desktop cards above the board header, including when a card
  opens from global search or the board creates its own stacking context.
  Collapsing the card leaves its title bar above the header.
- Show the card number in the opened card header when enabled on the board.
  The number also serves as a touch drag target in desktop mode when handles are off.
- Drag popups by their title bar with a mouse or a finger. Member Settings
  now has a title bar with a Close button.
- Opened desktop cards use a dedicated window drag handle when the
  desktop drag-handles preference is enabled.
- Move an opened desktop card by its header with a mouse or a finger.
  A tap on the caret still collapses the card, and the title still opens its editor.
- Verify in Chromium that reopened lists accept and release cards
  after repeated collapses and a page reload.
- Verify in Chromium that dragging a card away from viewport edges keeps
  the board and swimlanes at their existing scroll positions.
- Verify in Chromium that a drag at the viewport edge scrolls a long
  list and saves the card in its new position.
- Show the dropped card at its destination while the move is saving.
  Restore its original position if the server refuses the move.
- Keep formatted minicard titles within one pointer target so cards can
  be reordered by the title when drag handles are off. Chromium verifies
  both title and handle dragging.
- Align the card drag handle and actions menu in Mobile Mode and keep
  the swimlane handle in place when switching modes. Preserve keyboard move
  focus when the board refreshes.
- Reorder minicards with focused Move card up and Move card down buttons.
  After a move, focus returns to the same button on the card.
- Save card drags through the board move method. Chromium verifies that
  a fast touch drag moves the card without opening it and that cards with
  a parent can be reordered.
- Show localized search help for combining operators and preserve catalog
  examples. Verify Latin, Corsican and Southern Sotho in Chromium.
- Verify localized description and exact card-number search in Chromium.
- Verify in Chromium that localized board, list and swimlane filters
  combine correctly in global search.
- Verify in Chromium that moving a card from global search keeps the query
  and shows the card in its new list.
- Start the password-change scenario with fresh login-attempt counters
  so earlier sign-ins do not affect its rate-limit assertions.
- Compare renamed attachment downloads with the originally uploaded PNG
  in the HTML5 view tests.
- Run enabled card rules directly from minicards when Show on Minicard
  is enabled in Card Settings. Clicking a rule keeps the board open.
- Keep list summary and string-template HTTP checks in sync with cards
  added and renamed earlier in the fixture.
- Record attachment renames in History and support restore, undo, and redo
  of the filename. The file contents and attachment ID stay the same.
- Show At Risk reasons beside the dates on opened HTML5 cards. Repeated
  moves to earlier lists contribute to the opened card's score, and the
  Card pane controls the row's placement and visibility.
- Show Forecast beside the dates on opened HTML5 cards. The row gives
  both percentile dates when enough eligible history exists and explains
  when more completed cards are needed.
- Show checked and unchecked custom fields as icons on HTML5 minicards,
  with localized Yes and No labels. Unset fields stay hidden. The HTML4
  view continues to display the checkbox value as text.
- Edit checklist items as text from Checklist Actions with Markdown
  checkbox markers. Preview additions and removals before confirming.
  The save preserves metadata
  on matched items and records the edit in History for undo and redo.
- Select saved bulk checklist edits in the History page to restore them.
- Restore, undo, and redo saved bulk checklist edits from History,
  including item order, completion and additions or removals. The
  SQLite transaction refuses stale snapshots without applying any items.
- Return the checklist-edit permission error before validating a confirmation
  token. The shared browser suite verifies preview, cancel, stale confirmation,
  undo, redo, restore, and rejection of requests from outside the board.
- Show the 85th-percentile Forecast date on minicards when the board
  enables it. The tooltip also gives the 50th-percentile date, calculated
  from recent completed cards the viewer can access.
- Show At Risk on minicards in the Minicard pane's date order. The
  localized tooltip explains overdue dates, unfinished checklists,
  visible blockers, and inactivity when they reach WeKan's risk threshold.
- Run Pomodoro work and break countdowns from the card's Time section.
  Every fourth completed work interval starts a longer break. Completed
  and interrupted work adds to spent time and History.
- Start, interrupt, and stop Flowtime from the card's Time section.
  Stopping adds elapsed hours to spent time once and records the change
  in History.
- Show Flowtime interruptions and completed Pomodoro intervals on
  minicards for active sessions when their badges are enabled.
- Show Story and Task icons in the minicard's Scrum section, following
  the Minicard pane's section order and visibility.
- Offer String Template when creating a custom field from a card. Show
  the translated placeholder help only for that field type.
  Shared Chromium coverage verifies the help text and its literal
  placeholders in all 67 language cases in the spec.
- Render imported string templates that use the alternate `{%value}`
  placeholder syntax. Apply bounded regex replacements when PCRE2 is
  available, and preserve the literal expression if the engine is absent,
  the pattern is invalid or a resource limit is exceeded. Render Markdown
  links in HTML5 minicards and details. Chromium verifies this on macOS.
  Unmatched optional captures substitute an empty string. Shared Chromium
  coverage also checks global matches, whole-match substitution and literal dollars.
  Plain patterns support first and global replacement without PCRE2,
  including ASCII case-insensitive matches, original-case whole-match
  substitution and escaped dollar signs.
  Escaped punctuation in plain patterns works without PCRE2, including
  literal dots, brackets and backslashes.
  Plain patterns also match escaped tabs, line feeds, carriage returns,
  vertical tabs and form feeds without PCRE2.
  Escaped ASCII punctuation and spaces match literally in classes, repeats
  and captures.
  Shared Chromium coverage verifies repeated punctuation in both card views.
  Backslash-escaped ASCII whitespace also matches literally in patterns and classes.
  Escaped Unicode literals work in case-sensitive patterns, bracket ranges
  and repeated captures.
  Case-insensitive portable literal patterns match Kelvin sign with K and
  long s with S, preserving the original text in captured matches.
  The same folds apply to explicit members and ASCII ranges in bracket classes,
  while shorthand and POSIX classes retain ASCII membership.
  Shared Chromium coverage verifies the folded bracket ranges in both card views.
  Shared Chromium coverage verifies the original characters in both card views.
  Bell and escape character escapes also work in literals, classes and captures.
  The portable matcher also accepts ASCII control escapes such as `\cA`
  in literals, classes and captured repeats.
  Explicit octal escapes such as `\o{101}` work in the same contexts,
  including bracket ranges and supplementary Unicode characters.
  Zero-prefixed octal escapes work in the same contexts. Shared Chromium
  coverage verifies capture substitution from an octal bracket range.
  Inside bracket classes, octal escapes may also begin with a nonzero digit.
  Shared Chromium coverage verifies captures from these ranges in both card views.
  Two-digit hexadecimal escapes such as `\x2e` also work in plain
  patterns without PCRE2.
  Braced hexadecimal escapes such as `\x{1F600}` match Unicode scalar
  values, including supplementary characters.
  Use `\Q…\E` to match a run of punctuation literally without escaping
  each metacharacter individually.
  Shared Chromium coverage verifies their replacement in both card views.
  Plain patterns can anchor matches at the start or end of the value.
  With the multiline flag, plain patterns can also anchor at LF line
  boundaries without PCRE2.
  Absolute anchors `\A` and `\z` still match only at the value’s start
  and end when the multiline flag is enabled.
  Anchor-only patterns can insert text at the beginning or end of the
  value or matching lines without consuming any of the original text.
  Empty patterns support global insertion at UTF-8 character boundaries
  without splitting multibyte characters.
  A single dot matches one UTF-8 character without PCRE2, with the
  dot-all flag controlling whether it also matches line feeds.
  Standalone ASCII classes `\d`, `\w`, and `\s`, and their negated
  forms, also work without PCRE2.
  The portable `\N` escape matches one Unicode character other than a line feed,
  even in dot-all mode.
  The braced `\N{U+…}` form matches a specific Unicode scalar in repeats and bracket ranges.
  The portable `\R` escape matches Unicode newline sequences, including
  indivisible CRLF pairs, with exact, ranged and open-ended counts. Greedy
  and lazy repeats choose a newline boundary that lets the suffix match.
  The BSR_ANYCRLF and BSR_UNICODE prefixes select which newlines the escape matches.
  The LF, CR, CRLF, ANYCRLF, ANY and NUL newline conventions control dot matching, the
  non-newline atom and line anchors alongside other supported prefixes.
  Global empty matches advance over CRLF as a pair when the newline convention\n  recognizes it, in the portable matcher and the PCRE2 fallback.
  A leading `\G` anchors each match to its search start, so global replacement
  stops at the first gap.
  The assertion also works inside leading unquantified groups, including empty captures.
  Positive repeat counts also work for leading groups containing only\n  zero-width assertions and zero-count atoms.
  Portable sequences support horizontal and vertical Unicode whitespace
  atoms and their negations, including inside bracket classes.
  Portable sequences support Unicode general-category atoms such as `\p{L}`
  and `\P{Nd}`, including supplementary characters and repeated captures.
  Bracket classes combine general categories with literal members and support
  category and class negation.
  A leading caret inside the category braces also negates the category.
  Category names accept mixed case, embedded separators and the Any property.
  The Xan property matches Unicode letters and numbers in atoms and bracket classes.
  The Xwd property also includes nonspacing marks and connector punctuation.
  The Xps and Xsp properties match horizontal and vertical Unicode whitespace.
  The `(*UCP)` prefix enables Unicode-aware digit, space and word atoms
  and word boundaries in portable sequences, including shorthand escapes\n  inside bracket classes.
  The explicit UTF prefix works alone or with UCP in either order.
  The portable matcher accepts NO_AUTO_POSSESS, NO_START_OPT and NO_JIT\n  as leading optimization directives, including alongside UTF and UCP.\n  With UCP, portable POSIX classes use Unicode-aware membership. The Pascal
  suite verifies graphic and printable characters, punctuation, and fullwidth
  hexadecimal digits alongside the category and whitespace classes.
  The Xuc property matches characters permitted in universal character names.
  The ASCII property matches all 128 ASCII code points, including controls.
  The Pascal suite verifies the unassigned category and its negation beside
  BMP and supplementary letters, and checks an actual combining mark in a union.
  Shared Chromium coverage verifies the unassigned capture in both card views.
  Shared Chromium coverage verifies printable ASCII captures beside Unicode letters.
  Shared Chromium coverage verifies category captures in both card views.
  Portable bracket expressions also support ASCII POSIX classes and their
  negations, including case-insensitive lower and upper classes.
  Shared Chromium coverage verifies POSIX class captures in both card views.
  A closing bracket in the first member position is literal in positive
  and negated portable classes, including in captured repeats.
  Literal opening brackets also work beside POSIX classes and closing brackets.
  Shared Chromium coverage verifies the opening bracket beside an uppercase class.
  Shared Chromium coverage verifies the literal bracket in both card views.
  Standalone bracketed ASCII classes support ranges, negation, and
  case-insensitive matching without PCRE2.
  Bracketed classes can combine shorthand classes such as \d and \w
  with ranges and escaped punctuation, including in negated classes.
  ASCII hexadecimal escapes such as \x41 and \x{43} can also be used
  as bracket members and range endpoints without PCRE2.
  Shared Chromium coverage verifies hexadecimal ranges in both card views.
  Case-sensitive bracket classes also match Unicode literals and ranges
  without PCRE2, including supplementary characters.
  Shared Chromium coverage verifies emoji ranges in both card views.
  Shared Chromium coverage verifies mixed classes in minicards and open
  card details.
  A standalone class or dot can use greedy `+`, `*`, or `?` repetition
  without PCRE2, including global replacement across UTF-8 input.
  ASCII literals support exact counts such as `a{3}` in portable patterns,
  including within a capture group or an alternative.
  Shared Chromium coverage verifies exact literal counts in both card views.
  A standalone ASCII literal also accepts variable repetition, including
  greedy and lazy ranges and open-ended counts.
  A bounded ASCII repeat can appear between fixed literal text, as in
  `prea{2,4}!`. A single repeat in fixed text also accepts `+`, `*`, and
  open-ended counts such as `{2,}`.
  Line and absolute anchors can surround the full repeated sequence.
  Fixed text surrounding the repeat can include escaped punctuation and
  whitespace.
  Shared Chromium coverage verifies literal parentheses in both card views.
  Literal sequences can now combine several ASCII repeats, including adjacent
  greedy and lazy counts, without PCRE2. The matcher computes suffix matches
  without recursive backtracking. The shared Chromium case covers both card
  views, and the Pascal suite also checks empty matches and long nonmatches.
  Portable sequences also combine bracket classes, shorthand classes or dots
  with literal repeats. Counts apply to Unicode characters, and replacement
  preserves the original UTF-8 bytes. The forced-portable suite and shared
  Chromium test verify mixed sequences.
  Numbered captures can enclose mixed sequences or individual repeats.
  Named capture declarations also preserve their original group numbers
  for numbered replacement tokens in portable patterns.
  Portable named replacement tokens use the same capture history as numbered
  tokens and substitute empty text for skipped or unknown names.
  The PCRE2 fallback also substitutes named captures, including the first\n  participating group when duplicate names are enabled.\n  The portable suite verifies adjacent, nested and empty captures and
  greedy and lazy boundaries. Shared Chromium coverage verifies capture
  substitution in both card views.
  Mixed sequences can quantify hexadecimal escapes for ASCII and
  supplementary Unicode characters. The forced-portable suite verifies
  capture substitution and rejects surrogate escapes.
  Unbraced hexadecimal escapes accept one or two digits in literals, ranges
  and quantified captures.
  Braced hexadecimal escapes accept leading zeros while enforcing Unicode scalar bounds.
  Shared Chromium coverage verifies zero-padded escapes in both card views.
  Mixed sequences also accept `\Q…\E` quoted literals alongside repeats
  and captures, including Unicode and quotes that extend to the pattern end.
  Shared Chromium coverage verifies quoted captures in both card views.
  Empty quoted segments preserve how quantifiers bind to preceding literals
  and groups, including lazy modifiers.
  Shared Chromium coverage verifies group quantifiers across empty quotes.
  Groups containing one unquantified atom accept greedy and lazy
  quantifiers. Capture replacement uses the last matched iteration.
  The portable suite covers zero iterations, nesting and Unicode, and
  shared Chromium coverage verifies capture substitution in both card views.
  Quantifiers also repeat fixed-width groups of several atoms without
  PCRE2. The matcher keeps repeat boundaries aligned by Unicode character
  count and preserves the last iteration of nested captures. Shared Chromium
  coverage verifies a repeated letter and digit pair in both card views.
  Word-boundary assertions `\b` and `\B` work in portable mixed sequences,
  including beside quantified classes and inside captures. The Pascal suite
  verifies empty matches with Unicode input, and shared Chromium coverage
  verifies whole-word matching in both card views.
  Line and absolute anchors also work inside mixed capture groups without
  PCRE2. The Pascal suite distinguishes `^` and `$` from `\A` and `\z`
  under multiline matching. Shared Chromium coverage verifies both card views.
  The portable `\Z` anchor matches the end of input or immediately before
  a final line feed, including when multiline mode is enabled.
  Groups made entirely of zero-width assertions support finite and open-ended
  quantifiers. Positive counts test the same position once and captures stay empty.
  The same rule applies when the group also contains zero-count atoms.
  Shared Chromium coverage verifies these groups in both card views.
  Shared Chromium coverage verifies required and optional boundaries in both card views.
  Positive exact quantifiers can repeat variable-width groups within the
  200-atom expansion limit. Nested captures that participate in every
  iteration preserve their values from the last iteration.
  Exact-one groups retain nested optional captures, including when those
  captures are skipped on subsequent global matches.
  Exact repeats can also enclose greedy or lazy optional sections without
  captures of their own. An enclosing capture returns the last iteration.
  Exact repeats also keep the last participating value of nested optional
  captures when a later iteration skips them. Each global match starts
  with fresh capture state.
  Nested exact repeats preserve the most recent participating capture
  across inner and outer iterations.
  Consuming variable-width groups support finite greedy and lazy repeat
  ranges within the 200-atom expansion limit. The Pascal suite verifies
  zero-minimum ranges and captures retained across skipped iterations.
  The portable expansion limit includes atoms that follow a repeated group.
  The suite also verifies nested ranges, including optional captures
  carried across copies and lazy outer ranges that leave a suffix intact.
  Shared Chromium coverage verifies greedy and lazy ranges in both card views.
  Shared Chromium coverage verifies this behavior in both card views.
  A zero-count quantifier skips a variable-width group and substitutes
  empty strings for its captures while preserving the original numbering.
  The Pascal suite covers nested skips and Unicode empty matches. Shared
  Chromium coverage verifies capture numbering in both card views.
  Optional variable-width groups support greedy and lazy matching without
  PCRE2. The matcher tests the remaining pattern before choosing a branch,
  and captures from a skipped branch substitute empty strings.
  Quantified empty groups also preserve capture numbering without
  consuming text. The Pascal suite covers bounded and unbounded counts,
  and the shared Chromium case verifies substitution in both card views.
  Shared Chromium coverage verifies anchored repeated sequences in both card views.
  Shared Chromium coverage verifies open-ended repeats in both card views.
  Optional literals also accept `?` and `??` in fixed text, as in `colou?r`.
  Shared Chromium coverage verifies optional literals in both card views.
  Shared Chromium coverage verifies greedy and lazy repeats followed by
  a literal in both card views.
  Shared Chromium coverage verifies greedy and lazy literal ranges in both card views.
  Standalone classes and dots also accept exact, ranged and open-ended
  repetition counts such as `{2}`, `{2,4}` and `{2,}`.
  A trailing `?` makes standalone class repetition lazy, including
  patterns such as `\d+?` and `\d{2,4}?`.
  Repeated standalone classes and dots support start and end anchors,
  including multiline matching without PCRE2.
  A start anchor skips runs that begin outside the permitted line starts.
  Absolute anchors \A and \z also work with repeated classes and dots
  when multiline matching is enabled.
  Shared Chromium coverage verifies the absolute anchors in both card views.
  Shared Chromium coverage verifies complete-line matching for repeated
  digit classes in minicards and open card details.
  Unanchored literal alternatives such as `cat|dog` work without PCRE2.
  Individual branches can also use ^, $, \A, and \z without PCRE2.
  Shared Chromium coverage verifies multiline branch anchors in both card views.
  Literal alternatives can also check ASCII word boundaries with \b and \B.
  Shared Chromium coverage verifies word boundaries on captures in both card views.
  When branches match at the same position, the first branch wins.
  Global replacement reuses each branch’s next match and skips branches
  that have no matches left.
  Empty branches match without consuming a character. Global replacement
  advances to the next UTF-8 character boundary after an empty match.
  Shared Chromium coverage verifies this behavior in both card views.
  A single group around the whole pattern supports literal alternatives
  without PCRE2, including capturing with `$1`.
  A literal group can also have fixed text before or after it.
  ASCII literal patterns can match case-insensitively in mixed Unicode
  text without splitting characters. Unicode case folding uses PCRE2.
  Shared Chromium coverage verifies the original casing and adjacent Unicode
  text in both card views.
  Line and absolute anchors can surround the group and any fixed text.
  A group spanning the whole pattern can capture a repeated class or dot.
  Nested groups around the same text can substitute each numbered capture
  without PCRE2.
  Shared Chromium coverage verifies both captures in both card views.
  Nested captures can also include different amounts of fixed text, as
  in `(pre(cat|dog)!)`.
  Empty capture groups work alone or in fixed-text sequences, including
  zero-width global replacements on UTF-8 input.
  Shared Chromium coverage verifies empty captures in both card views.
  A sequence of fixed-text groups can substitute separate captures, as
  in `(cat)-(dog)`.
  Fixed-text groups can include escaped punctuation and whitespace.
  Consecutive captures can also include hexadecimal escapes, including
  Unicode code points that occupy multiple UTF-8 bytes.
  Shared Chromium coverage verifies multibyte captures in both card views.
  Shared Chromium coverage verifies escaped punctuation in both card views.
  Shared Chromium coverage verifies independent substitution in both card views.
  Shared Chromium coverage verifies both capture spans in both card views.
  Shared Chromium coverage verifies repeated digit captures in both card views.
  Shared Chromium coverage verifies complete-line captures in both card views.
  Shared Chromium coverage checks the captured branch and the whole match.
  Shared Chromium coverage verifies capture substitution in both card views.
  Shared Chromium coverage verifies branch order in both card views.
  Regex replacement tokens can insert the text before or after a match,
  including on hosts without PCRE2.
  Shared Chromium coverage verifies the rendered result in minicards and
  open card details.
  Plain patterns also support ASCII word boundaries with `\b`, including
  whole-word replacement and insertion at word edges.
  Use `\B` to match positions that are not ASCII word boundaries.
  The checked Pascal regression covers both the normal build and a build
  with no loadable PCRE2, including invalid patterns and the output limit.
  Shared Chromium coverage verifies complete-line replacement in the
  minicard and open card details.
- Render card, board, list, and swimlane titles in string-template custom
  fields. Templates can URL-encode item values and titles, and render
  consistently in card details and minicards.
- Add, rename, and remove single-select and multi-select dropdown options
  from the card picker. Renaming preserves card selections, and a stale
  editor cannot overwrite newer option changes.
- Edit a string-template field's format and separator from the card
  picker. Saved items keep their original values, and an empty separator
  joins them directly.
- Change a currency field's code from the card picker. Saved amounts and
  other field settings are preserved.
- Include date custom fields in list-header ranges from the card picker.
  The badge shows the earliest and latest eligible dates and counts the
  open cards with a valid date in the tooltip.
- Show the smallest and largest numeric values and the number of open
  cards with a value in the list-total tooltip.
- Include numeric custom fields in list-header totals from the card
  picker. Each swimlane row counts its own open cards and respects
  viewer permissions and Story or Task field restrictions.
- Choose Story, Task, or the ordinary kind from Card Actions. The card gains
  missing fields for the selected kind and keeps saved values when switching.
- Limit a custom field to Story cards, Task cards, or both from the card
  picker. Card details and minicards hide the field on other cards and keep
  existing values.
- Board admins can set admin-only visibility and read-only values from the
  Custom Fields picker. Members can still see a read-only value on the card.
- Delete a custom field from the card picker after confirming the field and
  board. Shared fields and their values stay on the other boards that use them.
- Edit a custom field's name and four card display settings from the card's
  Custom Fields picker. Editing is available to admins of every board that
  shares the field, and preserves existing card values.
- Preview farbfeld attachments with transparency in the gallery and in
  Excel exports. Recognize ordinary .ff uploads with a generic media type
  and retain the original download.
- Undo and redo card dependency additions, edits and removals. Replay
  preserves later edits when the current edge list differs from the saved
  snapshot. Verified on linked and CLI SQLite.
- Restore a selected dependency snapshot from card History. It supports
  legacy target IDs and sparse objects, preserves saved metadata, and
  refuses missing or archived targets. Verified on linked and CLI SQLite.
- Record REST card dependency additions, edits and removals in History.
  The snapshots preserve edge metadata, and no-op edits add no rows.
- Add an Assigned By picker for board members. Record additions and removals
  in card History, with undo and redo verified on linked and CLI SQLite.
- Undo and redo requester and assigner History changes when the card's
  current list still matches the saved snapshot. Keep later edits intact.
- Record requester additions and removals from the card picker in History.
  The rows save both lists for restore, and duplicate clicks add no rows.
- Restore selected requester and assigner snapshots from card History.
  The restore checks active board membership, edit permissions and the
  board's field settings before replacing the saved list.
- Label requester and assigner changes in card History as Requested By
  and Assigned By, using the viewer's language.
- Show voting questions and Planning Poker estimates in card History.
  The localized summary leaves individual ballots out of the table.
- Verify PAM and WBMP attachment previews in board Excel exports on linked
  and CLI SQLite, including omission of malformed files and original downloads.
- Generate GIF thumbnails and Excel previews on macOS with giflib.
  Previews use the first frame and preserve transparency.
- Preserve full relation and field names when collecting board exports.
  macOS HTTP tests on linked and CLI SQLite verify that Excel workbooks embed
  valid TIFF previews and skip truncated TIFFs.
- Preview TIFF attachments in the gallery and Excel exports on macOS when
  libtiff provides both allocation limits. Original downloads remain available.
- Preview type 0 Wireless Bitmap (WBMP) attachments while preserving the original file.
  Valid .wbmp uploads sent as application/octet-stream also get previews.
  Native HTTP tests cover Excel embedding, truncated input, and exact downloads.
- Verify dimensions and payload length before recognizing generic
  farbfeld uploads. Truncated and oversized files remain downloadable
  with their original MIME type.
- Recognize valid ICO uploads sent as application/octet-stream for thumbnails
  and Excel previews. Invalid or truncated icons remain downloadable.
- Recognize valid TGA uploads sent as application/octet-stream for thumbnails
  and Excel previews. Truncated and invalid files retain their original bytes.
- Recognize valid QOI uploads sent as application/octet-stream for thumbnails
  and Excel previews. Invalid uploads keep their original MIME type and bytes.
- Recognize valid PCX attachments uploaded as application/octet-stream so
  they can be previewed and embedded in Excel. The upload tests cover
  uppercase extensions, truncated data, and byte-for-byte downloads.
- Render X10 bitmap attachments in thumbnails and Excel exports. Workbook
  coverage checks 16-bit scanline padding, pixel order, and rejection of
  truncated and out-of-range words. Generic .xbm upload tests cover uppercase
  extensions, Excel preview dimensions, and original downloads for both valid
  and invalid X10 bitmaps.
- Render X11 bitmap (XBM) attachments as thumbnails and inline Excel
  previews. Recognize valid .xbm uploads sent as application/octet-stream.
  Native HTTP tests cover pixel output, truncated and oversized input,
  embedded previews, and byte-for-byte original downloads.
- Preview Windows cursor (.cur) attachments and embed them in Excel using
  the existing PNG and bitmap icon decoders. Native HTTP tests cover
  generic uploads, truncated payloads and mismatched icon headers. The
  bitmap-backed cursor fixture also verifies exact RGBA values in Excel.
- Recognize GIF and TIFF attachments uploaded as application/octet-stream
  when their Linux or macOS decoders are available. Native HTTP tests
  cover inline Excel previews and original downloads of valid and
  truncated files.
- Recognize valid PNG and JPEG attachments uploaded as
  application/octet-stream. Native HTTP tests cover uppercase extensions,
  inline Excel previews, and byte-for-byte original downloads.
- Recognize valid WebP files uploaded as application/octet-stream when
  libwebp is available. The native HTTP tests verify the Excel preview
  and byte-for-byte downloads of valid, truncated, and invalid uploads.
- Recognize valid BMP files uploaded as application/octet-stream for
  thumbnails and Excel previews. Short headers and truncated pixels
  remain downloadable with their original MIME type.
- Recognize valid visual PAM uploads sent as application/octet-stream for
  thumbnails and Excel previews. Invalid uploads remain downloadable.
- Recognize valid PBM, PGM, PPM and PNM attachments uploaded as
  application/octet-stream. Native HTTP tests cover ASCII and binary
  inputs, inline Excel previews, and original downloads for valid
  files and rejected previews.
- Preview visual Netpbm PAM attachments, including grayscale, RGB and alpha
  with 8- or 16-bit samples. Downloads retain the original PAM bytes.
- Index uploaded PDFs for board search using `pdftotext` or `mutool`.
  Try `mutool` if `pdftotext` fails or returns no text, within the same
  extraction deadline. On macOS, fall back to PDFKit in a bounded child
  process when the command-line tools cannot extract text. Failed, oversized
  or timed-out extractions leave the original upload available for download.
  HTTP tests verified indexing, download and deletion on macOS with
  neither command-line extractor installed, using linked and CLI SQLite.
- Index uploaded XLSX worksheets for board search, including referenced
  shared strings, inline cell text and cached formula results. Preserve
  the original workbook for download.
- Index uploaded PPTX slide text for board search in slide-number order.
  Keep speaker notes out of the index and preserve the original download.
- Index the main body of uploaded DOCX attachments for board search.
  Text split across Word runs stays searchable. Invalid or oversized
  document XML leaves the original attachment available for download.
- Show localized dependency types and readable card titles in History.
  Keep the saved ID when a target is missing or inaccessible.
- Show item titles and checked, unchecked, added and removed states in
  History summaries for saved bulk checklist edits.
- Read minicard visibility flags together when rendering a board. This
  keeps the flags consistent during updates and reduces SQLite CLI calls.
  Older integer flags and card-level defaults still apply.
- Correct JPEG thumbnail orientation with older Free Pascal image readers.
  This includes both EXIF byte orders and the legacy image/pjpeg MIME type.
- Return Scrum swimlane purposes, assignments and revisions alongside list
  metadata in the HTML5 board planner. Preserve complete planning date and
  report setting names on older Free Pascal compilers.
- Save minicard visibility settings through the same board update method
  as card settings, including color and requesters.
- Keep full Azure DevOps and Microsoft Lists metadata column names in CSV
  import reports, including Board Column Done and Retention Label Applied.
- Import flat and tree-query Azure DevOps Boards CSV through the HTML5 page
  or REST API. Preserve work item hierarchy, columns, lanes, descriptions,
  people, labels, dates, completed work and custom fields. The import report
  lists skipped metadata, untitled rows and invalid dates.
- Import Microsoft Lists CSV by pasting the export or uploading a file.
  Map statuses to lists and preserve descriptions, dates, labels, people,
  and checkbox and text columns. The import report lists skipped SharePoint
  metadata, rows without titles, and dates that could not be parsed.
  Verified both input paths and the import report in Chromium.
- Verify actual browser downloads for Azure DevOps Boards and Microsoft Lists
  and that each follows the board menu’s selected field groups.
- Export Microsoft Lists CSV from the board menu and REST API. Preserve
  selected dates, checkbox and numeric values, and clean custom column
  names without duplicating built-in columns.
- Export Azure DevOps Boards CSV from the board menu and REST API. The
  export maps work-item types and states, preserves selected custom
  fields, and includes selected checklist items in the description HTML.
- Resolve Notion CSV dropdown names, including multiple selections, and
  preserve checkbox captions and numeric custom fields.
- Resolve Pivotal Tracker priority dropdown labels and leave negative
  estimates blank in CSV, matching the shared export contract.
- Resolve Quire CSV priority dropdowns to their labels and retain the
  Medium default when priority is excluded.
- Export Linear priority dropdown labels and verify that field selection
  also controls the estimate column.
- Export readable Redmine dropdown labels, including Priority and Category,
  using the same custom-field conversion as ClickUp CSV.
- Resolve TickTick folder and priority dropdowns to their labels before
  writing CSV. The shared suite verifies both mappings and field selection.
- Export ClickUp dropdown labels instead of stored option IDs, including
  quoted multi-selection cells and priority labels.
- Map numeric ClickUp priorities 1–4 to urgent, high, normal and low in
  CSV exports. Shared tests verify priority and custom field selection.
- Verify TickTick CSV folder, priority and recurrence mappings and omission
  when the corresponding field groups are excluded.
- Verify Todoist CSV start dates and deadlines, indented checklist steps,
  comments as notes, and omission of groups excluded from export.
- Run all shared cross-board card move cases in Chromium, including the
  REST round trip that carries the comment and checklist with the card.
- Move or copy checklists from the card menu. Retain completion and item
  details, and assign distinct IDs to copied checklists and items. Chromium
  verifies same-board and cross-board transfers. Activities follow the
  checklist’s card reference on a round trip and retain their original board.
- Keep the Enter-to-submit preference current when opening a card. Shared
  Chromium cases verify single checklist creation by click, Enter or Control+Enter.
- Verify the translated Latin card export title and Kanboard and Asana
  export selection for comments and checklists.
- Set all board-managed visibility flags on the Card or Minicard side
  through the column method. Save the Scrum flags with the same update
  and retain the viewer’s personal choices.
- Resize swimlanes by dragging their lower edge. Store each height in the
  viewer’s profile and hide the handle while the board’s height lock is on.
- Resize lists from their inline edge in left-to-right and right-to-left
  boards. Shared board width applies to every list and the width lock
  hides resize handles.
- Add Select all and Unselect all to the Draggable columns for swimlanes,
  lists and cards, and to the Settings columns for swimlanes and lists.
  Board members can inspect the Card drag settings with read-only controls.
- Refresh an open board when its label definitions or card labels change.
  The shared Chromium test verifies AND, OR and exclusion in the label filter.
- Refresh the board after a card collection-method edit. The method also
  clears descriptions and changes archive status using the normal card
  activity and notification paths.
- Run the shared Chromium cases for list folding across reloads, Calendar
  title filters, and the Card Settings section layout.
- Record date changes from the REST card update and notify watchers when a
  date is set or cleared, using the same activity as the HTML5 view.
- Notify watchers when a card date is set or cleared in the HTML5 view.
  Shared Chromium coverage verifies all four date fields through HTML5 and
  REST, including that clearing an empty date sends no notification.
- Shared Chromium coverage verifies that History preserves fractional spent
  time at full precision when undoing a correction and redoing a zero value.
- Undo and redo card label, member and assignee changes from History.
  Replay checks that the current assignments still match the recorded change.
- Undo and redo checklist and item title edits, checklist visibility changes,
  and item completion from History.
- Undo and redo comment text edits from History. Check the current text
  before replay to preserve changes made after the History entry.
- Shared Chromium coverage verifies the History entry and watcher notice
  when a list is restored from the archive, including undo and redo.
- Recheck the destination list limit inside the archive restore transaction.
  A refused restore leaves the card and its History intact.
- Undo and redo both the placement and archive-state rows for a card
  restored to another list. Preserve its move reason during replay.
- Record the old and new placement in History when an archived card is
  restored to another list, alongside the archive-state change.
- Restore a card into the chosen list’s swimlane. The restore event records
  the destination and notifies its list watchers.
- The shared Chromium activity and notification suite passed all 37 cases
  in both WeLite and Weddy against FerretDB.
- Shared Chromium coverage verifies that HTML5 card member additions and
  removals notify watchers and name the affected member.
- Keep the label name from the time it was added or removed in the
  notification, even after someone renames the label.
- Preserve the original custom field name in creation notifications after
  the field is renamed.
- Verify watcher notices for HTML5 card archiving, single-card restoration
  and Restore all with the shared Chromium test.
- Notify card watchers when a description changes through HTML5 or REST.
  The translated notice links to the card. Identical saves add no notice.
- Notify card watchers of REST title changes with the previous and new
  titles. The activity commits with the card edit.
- Notify card watchers when the HTML5 card title changes. The notice shows
  both titles and links to the card. Repeating the same title is silent.
- Shared Chromium coverage verifies watcher notices when a ZIP is imported
  into an existing board. The importer receives no copy.
- Record an import activity in the same transaction as its board. The
  shared Chromium test verifies attribution for REST imports.
- Verify HTML5 and REST custom field creation notices in shared Chromium
  coverage. Both entry points name the field and notify each watcher once.
- Shared Chromium coverage verifies watcher notices when the HTML5 card
  form sets or clears a custom field value. Identical saves add no notice.
- Clear a custom field value with REST JSON null. The tray names the field
  and links the card using the translated clearing message.
- Record custom field value changes and notify card watchers. The shared
  REST test verifies the displayed value and suppression of identical retries.
- Notify board watchers when a custom field is deleted through REST.
  The notification retains the field name.
- Notify board watchers when a custom field is created. The shared REST
  test verifies the notification and field name in both apps.
- Show deleted card titles as text in notifications. Chromium verifies
  REST deletion notifications reach list and card watchers once.
- Move cards across boards through REST using the destination board, list
  and swimlane IDs. Save the move reason and notify destination watchers.
- Notify destination list watchers when selected cards move to another
  board. The activity retains the source board and placement.
- Notify destination list watchers when selected cards move within a board.
  Only cards that change list or swimlane produce an activity.
- Include the reason in REST card move activities and guard against saving a
  move from stale placement. Chromium verifies destination list notices.
- Notify watchers when a card is created. The notification commits with
  the card and its creation activity. Chromium covers HTML5 and REST.
- Notify list and board watchers when REST archives or restores a card and
  when HTML5 restores it. Restore events name the destination list and lane.
- Let card editors delete their own comments from the HTML5 card. The
  notification tray retains the deleted text.
- Verify that HTML5 comment creation and edit notifications retain their
  text after REST deletion. The shared Chromium checks pass in both apps.
- Notify watchers of new REST comments. The original text remains visible
  in the notification after later edits or deletion.
- Notify board watchers when a card attachment is deleted. The drawer keeps
  the filename. The shared Chromium test covers REST deletion in both apps.
  Native HTTP tests verify upload and deletion with linked and CLI SQLite.
- Notify watchers when a card attachment is uploaded. The notification
  names the file and commits with the attachment registration.
- Notify watchers of comment edits and REST deletions. The drawer retains
  the text from the activity, even after another edit or deletion.
- Notify watchers when REST creates a checklist or an item, including initial
  items, and when REST deletes the checklist. The tray retains its title.
- Notify watchers of REST checklist item completion and checklist completion
  or reopening. Repeating the same completion state creates no activity.
- Notify watchers when a checklist item is deleted through REST. The tray
  retains the item title and a repeated delete returns 404.
- Notify watchers when HTML5 removes a checklist item and show its title
  after deletion. Shared Chromium coverage verifies both apps.
- Notify watchers when HTML5 adds a checklist or checklist item, or removes
  a checklist. The removal notification retains the checklist title.
- Notify watchers when an HTML5 checklist item is checked or unchecked and
  when its checklist is completed or reopened. The item, activity and tray
  updates commit together. Chromium verifies the workflow in both apps.
- Show the assigned user in the notification tray when REST adds or removes
  a card member or assignee. The shared Chromium test checks notification
  delivery and repeated requests in both apps.
- Notify watchers when a card label is added or removed through HTML5.
  The tray names the label. The label change, activity and notifications
  commit together. Chromium verifies the workflow in both apps.
- Record a board creation activity from HTML5, REST, and conversion of a
  card into a board. The activity commits with the new board.
- Notify board watchers when a member is added or removed. The tray names
  the affected member. Adding an existing member creates no duplicate.
- Share Chromium coverage for undoing and redoing a swimlane archive.
  Redo uses the original cards and leaves later cards alone.
- Share the swimlane archive and restore browser test with Weddy. It
  checks watcher notification and keeps independently archived cards archived.
- Notify watchers when a list or swimlane is deleted. The notification
  retains the deleted item's title.
- Notify watchers when a list or swimlane is archived or restored.
  The activity and notifications commit with the archive state change.
- Notify watchers when the title of a board, list or swimlane changes.
  Saving the existing title leaves the activity log and notifications alone.
- Notify board watchers when someone creates a list or swimlane through
  HTML5 or REST. The new container, activity and notifications commit
  together. The shared Chromium test checks that the author gets no copy.
- Show the mixed-selection pop-up when only some selected cards have a
  label or member. The same WeKan Chromium case for issue #6694 passes
  against WeLite and Weddy.
- Add or remove a board member on selected cards. Other card memberships
  are preserved, and a user outside the board cannot be added.
- Add or remove a board label on selected cards from the multi-selection
  sidebar. The shared Chromium test covers mixed labels, preserving other
  labels, and refusing a batch with an invalid card.
- Move an opened card to another writable board from its Move Card menu.
  The move remaps labels by name, keeps destination members, and moves
  the card’s comments, checklists and attachments with it. Chromium checks
  that the comment appears on the destination board and leaves the source.
- Rename a swimlane from its HTML5 board header. History records the
  previous and new names so the change can be undone.
- Hide the opened card’s description section when the board disables both
  its title and its text.
- Verify that hiding labels and members on opened HTML5 cards preserves
  the separate Requested By field.
- Honor the opened card’s attachment gallery setting and show the live
  attachment count in its heading when enabled.
- Honor the board’s checklist, subtask and comment visibility settings
  on opened HTML5 cards.
- Show the selected cover image on opened HTML5 cards. The board can hide
  it independently of minicard covers.
- Honor the checklist section heading and total progress settings on
  opened HTML5 cards.
- Honor separate visibility settings for checklist titles and due dates
  on HTML5 minicards.
- Add Show List on Minicard to the card actions menu, including for
  linked cards with a writable source.
- Save the card’s minicard list preference through the cards update method.
- Show the current list title on HTML5 minicards when requested by the
  board or the card.
- Show the readable parent title or ancestor path above or below the
  HTML5 minicard title, according to the board’s parent-card settings.
- Show subtask progress on HTML5 minicards. Completed and archived
  subtasks count as done when the viewer can read them.
- On shared stores, show the live text note count on HTML5 minicards
  when enabled in Card Settings.
- List the five newest live attachments on HTML5 minicards, newest first.
- Show card stickers on HTML5 minicards according to Card Settings,
  using the readable source card for linked minicards.
- Show Planning Poker on HTML5 minicards, with a highlight for the
  viewer’s vote and the estimate after the round ends. Linked minicards
  use the readable source card.
- Show positive and negative vote counts on HTML5 minicards for signed-in
  viewers and highlight their choice. Links use the readable source card.
- Show filled custom fields on HTML5 minicards when enabled, honoring
  field visibility and labels. Linked minicards use the readable source.
  The shared #6811 browser case checks blank values, zero and unticked checkboxes.
- Render dates within the HTML5 minicard date row in the order set in
  Card Settings.
- Use each date’s minicard visibility choice when set, falling back to
  the corresponding card setting for older boards.
- Let the minicard member visibility choice override the board-wide
  member setting, which still applies when the minicard choice is absent.
- On a shared store, honor the site settings that hide minicard collapse
  and card actions while keeping each board’s preferences intact.
- Open the card actions menu from writable HTML5 minicards when enabled
  in Card Settings. Without JavaScript the link opens the card. The
  shared Chromium spec checks that the menu opens actions for that card.
- Show a direct link to the readable source card or board in the HTML5
  minicard title when enabled in Card Settings.
- Honor the minicard collapse setting. Disabling it keeps cards expanded
  and preserves personal folds for when the setting is enabled again.
- Honor the minicard cover visibility setting and place visible covers
  immediately below the title.
- Place minicard labels above or below the title and honor the viewer’s
  label text preference. Linked minicards use labels from the readable
  source card.
- Show the swimlane name on HTML5 minicards when enabled. Linked minicards
  use the swimlane of the readable source card.
- Show the stored sorting number on HTML5 minicards when both the board
  and Minicard settings enable it.
- Show the comment count on HTML5 minicards independently of comment
  previews. Linked minicards count comments on the readable source card.
- Show the live attachment count on HTML5 minicards when enabled in
  Card Settings. Linked minicards count attachments on the readable source card.
- Show the count of visible card dependencies on HTML5 minicards when
  enabled in Card Settings. Linked minicards use the readable source card.
- Show the creator's avatar on HTML5 minicards when enabled in Card
  Settings. Linked minicards use the creator of the readable source card.
- Show up to five attachment names on HTML5 minicards when Card Settings
  enables the attachment list. Linked minicards use readable source cards.
- Show card numbers in HTML5 minicard titles when Card Settings enables
  them. Use the board key when valid and the readable source number for
  linked cards.
- Show spent time on HTML5 minicards as a duration, with WeKan's
  overtime color. The badge follows Card Settings and reads the source
  of a linked card only when the viewer can read it.
- Show Assigned By on HTML5 minicards, using the free-text value and
  selected active board members. Linked minicards use the readable
  source card. The badge follows Card Settings visibility and order.
- Edit the source card's picked requesters from linked HTML5 card details.
  The picker uses active members of the source board and requires edit
  access on both boards.
- Add and remove active board members as requesters on local HTML5 cards.
  The card details and minicard show the selected people, and adding the
  same requester again keeps a single entry.
- Show the source card's requesters on a linked HTML5 minicard when the
  viewer can read the active source card. Use its board to resolve the
  requester identities.
- Resolve rule trigger variables against the card that raised the activity.
  A move can match the list named by a readable custom field. Admin-only
  fields are excluded, and the shared Chromium test covers matching and
  nonmatching cards.
- Match Scrum snapshot lists by ID or by a title that is unique in both
  the source and destination.
- Report missing snapshot cards separately from cards whose lists cannot
  be matched in Scrum transfers.
- Undo and redo a Scrum transfer that changes only one existing card.
- Report an unmatched Scrum event follow-up card as not transferred while
  retaining the event and the follow-up cards that match.
- Undo and redo imported active Scrum sprints. Redo checks that the
  destination board still matches the sprint’s start snapshot settings.
- Undo and redo imported cancelled Scrum sprints, restoring their reasons,
  cancellation times and recorded start snapshots.
- Undo and redo mixed Scrum imports that include closed sprints, inline
  lifecycle snapshots and daily observations in one transaction.
- Undo and redo imported Scrum card assignments with planned records
  and events, advancing the changed cards’ Scrum revisions.
- Undo and redo imported Scrum events with their planned records. Events
  outside the import still prevent removal of a sprint they reference.
- Undo and redo an import of multiple planned Scrum sprints and releases
  together in one transaction.
- Undo and redo imported daily observations along with a standalone closed
  sprint. Later observations prevent undo from deleting that sprint.
- Undo and redo an imported standalone closed sprint with inline start and
  close snapshots when no other records depend on it.
- Undo and redo an imported standalone planned sprint from board History.
- Validate that imported daily Scrum observations use the settings of
  the matching sprint start snapshot.
- Validate sprint lifecycle and snapshot timestamps before previewing or
  applying a Scrum transfer.
- Copy a standalone swimlane with its lists and cards, remapping Scrum
  planning references when the destination is another board.
- Copy a standalone list and its cards to a destination swimlane, preserving
  the list Scrum category and starting the copy at revision 1.
- Remap swimlane Scrum sprint and release references when moving between
  boards, preserving the purpose and advancing the revision.
- Move and rename a standalone swimlane through the shared move operation,
  retaining its Scrum purpose and revision when it has no planning references.
- Reject invalid or cyclic sprint rollover chains before previewing or
  applying Scrum transfers.
- Report omitted Scrum rollover targets in transfer previews and import
  results when the referenced sprint cannot be imported.
- Skip and report Scrum sprints whose snapshot estimate field cannot be
  matched, while importing the other eligible records.
- Match numeric estimate fields by ID or unique name when restoring sprint
  snapshots and daily observations from a Scrum transfer.
- Save Scrum import loss reports with the board and show them to board
  administrators after the import.
- Recheck snapshot list matches in the Scrum import transaction. Snapshots
  with unmapped lists stay partial and report totals for the retained cards.
- Record imported Scrum planning and card changes in one board History
  entry, committed atomically with the import.
- Save daily Scrum observations for newly imported sprints in the same
  transaction, with their snapshot card and list IDs remapped.
- Restore sprint start and close snapshots when importing Scrum planning,
  matching their cards and lists to the destination board.
- Apply supported Scrum transfers from the Sprints view after previewing
  their changes. Files requiring additional import support remain previewable.
- Save Scrum events with remapped sprint and follow-up card references
  in the same transaction as the imported planning records.
- Save matched cards’ Scrum metadata and remapped sprint and release
  assignments in the same transaction as new planning records.
- Save new planned Scrum sprints and releases through the transfer API.
  Reusing the same file matches the imported records without duplicates.
- Report unresolved card sprint and release references in Scrum transfer
  previews and preserve existing releases when no incoming release matches.
- Preview a selected Scrum transfer file from the Sprints view, including
  counts and unmatched references, before changing the destination board.
- Include daily observations for new sprints in Scrum transfer previews.
  Skip observations for sprints already present on the destination board.
- Include card changes in Scrum transfer previews by matching cards by ID
  or by card number and title and reporting unmatched cards.
- Preview Scrum planning-only transfers through the board administration
  API, reporting new and matched planning records without writing to the board.
- Download a WeKan JSON board export with Scrum planning directly from
  the Sprints view when board administration and export access allow it.
- Preserve Scrum settings in REST board copies with revision 1. Copies use
  Planning Poker when the source estimates from an uncopied custom field.
- Copy Scrum events in REST board copies and remap their sprint and
  follow-up card references.
- Copy daily Scrum observations with their sprint, card and list IDs
  remapped. Remap the sprint rollover target on copied sprints as well.
- Preserve sprint start and close snapshots in REST board copies, with
  copied card and list IDs and totals recomputed for the retained rows.
- Remap swimlane assignments to copied planned sprints and releases in REST
  board copies, retaining the swimlane purpose and starting at revision 1.
- Remap card assignments to copied planned sprints and releases in REST
  board copies. Preserve backlog rank and start the card at Scrum revision 1.

- Copy planned Scrum sprint and release records through REST with fresh
  IDs and revision 1, preserving their names, dates, goals and notes.

- Preserve list Scrum categories with a fresh revision when copying a
  board through REST.

- Preserve Scrum metadata and start at revision 1 when cloning lists or
  swimlanes on the same board through the selection tools.

- Keep native SQLite Scrum metadata associated with its list or swimlane
  when a mixed selection moves across boards. Lists attached to a moved
  swimlane retain their categories and revisions as well.

- Preserve the Scrum category and revision when moving a swimlane
  across boards creates a copy of its board-wide list.

- Start copied cards and subtasks at Scrum revision 1. Across boards,
  match references to uniquely named usable sprints and releases and
  clear board-specific ranking and past sprint membership.

- Undo, redo and restore Scrum list and swimlane metadata. History
  entries carry the list or swimlane ID, and replay advances the revision
  with the metadata update in the same transaction.

- Save Scrum list categories and swimlane sprint, release and purpose
  through revision-checked methods. Return these fields in Scrum board
  data and record edits in Scrum History.

- Edit Scrum settings from the Scrum views. Board administrators can
  set the product goal, definition of done, working days, accountabilities,
  estimate source and unit, and completion policy.

- Create and edit releases and sprint events from Sprints. Preserve
  event times and follow-up card links, and show scope and completed
  estimates for every release a card belongs to.

- Open Sprints from the board view menu. Administrators can create,
  edit, start, close or cancel a sprint. Closing can move unfinished
  cards to another planned sprint. The selected sprint shows its cards.

- Open Product Backlog from the board view menu. Browse unassigned sprint
  work by backlog rank and edit the sprint, releases, rank, work item type
  and acceptance criteria from the table. Show more loads the next 100 cards.

- Read Scrum board data with planning records, visible cards and scoped
  sprint report totals. Return snapshot headers without individual rows.
  Sprint report workbooks include the chart title and the partial snapshot
  label for assigned-only readers.

- Open Velocity from the board view menu to compare closed sprint
  snapshots. Chart scales group sprints by estimate unit, estimate
  source, custom field and completion policy. The same assignment
  filtering governs Velocity and Sprint Report.

- Show the closed sprint snapshot summary with cards, estimates, unknown
  estimates and planned working days. The summary and exports share the
  same totals, and assigned-only readers see their cards’ totals.

- Open Sprint Report from the board view menu and choose a sprint to
  render the daily observations and scope-change charts. The scope chart
  displays a warning when History cannot reproduce the stored snapshot.

- Replay sprint scope and remaining estimates through the Scrum History
  method. Flag discrepancies against stored snapshots and restrict an
  assigned-only member’s totals to their assigned cards.

- Restore the selected Scrum History row of a multipart sprint close.
  Restoring a row containing card changes replays those cards. The row
  containing the sprint restores its state.

- Undo and redo sprint closes that span several Scrum History
  rows. Check the completeness and integrity of the batch before applying
  the sprint changes, card changes and undo flags in one transaction.

- Undo, redo and restore sprint close and its card changes together when
  they fit in one Scrum History row. A later Scrum edit on any affected
  card blocks undo without changing the sprint or the other cards.

- Record sprint close and its card changes together in Scrum History.
  The entries include pre-close and post-close metadata and use a shared
  batch ID when the record limit requires multiple rows.

- Undo, redo and restore sprint start and cancellation from Scrum History.
  Reusing the original commitment checks that its stored snapshot is
  available and that reactivation matches the board’s estimate settings.

- Record sprint start and cancellation in Scrum History. The entries
  preserve the original commitment snapshot and the cancellation reason.

- Undo and redo Scrum planning record creation and restore missing records
  from History. Block deletion of referenced sprints and releases.

- Undo and redo edits to saved Scrum planning records and restore an
  earlier snapshot of an existing record. Recheck event references before
  replay, preserve the record identity and advance its revision.

- Record sprint, release and event creation and edits in Scrum History.
  Entries include before and after snapshots in the shared format, and
  rejected saves leave no history entry.

- Resume an interrupted sprint rollover from the Sprints view when the
  closed sprint stores its pending card moves inline. Board administrators
  can complete the remaining moves after reloading the board, including
  plans that move unfinished cards and clear completed cards’ sprint assignments.
  Each click sends one recovery request.
  Administrators can also resume saved rollover chunks in a shared database.
  Each chunk commits with its card changes in the original close’s History batch.
  Shared Chromium coverage verifies that recovery respects an active
  rollover lease from another server and can continue after it expires.
  The shared Scrum rollover and snapshot-limits suites pass in WebKit on
  macOS, including a 10,001-card close, an 800-card undo and History job status.
  Ten shared Scrum History cases also pass in WebKit, including conflict
  handling and retrying an undo after a lost reply.
  Set `WEKAN_PLAYWRIGHT_ALL=1` to select additional browser projects in the
  WeLite test runner.
  A process restart test verifies that startup resumes a pending rollover
  from disk and records its card move in the original History batch.
  Sprints shows administrators how many cards were processed and displays
  the saved warning if recovery stops on a conflicting card.
  Closing a sprint with more than 2,000 cards in a shared database saves
  the rollover plan before returning. The maintenance worker moves the cards
  in chunks, and Sprints refreshes the progress while it runs.
  Alternate board views skip rendering the regular swimlane canvas. Shared
  Chromium coverage verifies a 10,001-card sprint close and its final report.
  It also verifies that a metadata-heavy close spans several History rows
  and one undo restores all 800 card assignments and the active sprint.
  Sprints refreshes the progress of a running History job from a shared
  database and shows its saved error and retry instructions if it stops.

- Resume an interrupted single-row sprint close undo or redo from a legacy
  shared History checkpoint. Preserve card revisions for moves already
  applied and retire the checkpoint in the same transaction as the replay.
  Preserve the sprint revision too when it matches the applied checkpoint.
  A checkpoint for one row of a sprint close can also resume the whole
  batch. The shared 800-card undo verifies that an already-restored card
  keeps its revision and all remaining cards regain their sprint assignment.
  The same shared test verifies recovery of the multi-row redo, including
  the unchanged revision of a card whose move was already applied.
  Batch recovery also keeps previously finalized rows and their timestamps
  while verifying that their card and sprint changes are still in place.
  Report a Scrum conflict if a finalized row’s card was edited, preserving
  the newer metadata and the pending checkpoint.
  Retrying a recovered redo with the same request ID returns the saved
  result without advancing the sprint revision or writing another History row.
  Concurrent retries also read the saved result when another request
  completes checkpoint recovery first.
  Shared Chromium coverage verifies that a conflicting newer card edit
  leaves the card, closed sprint and checkpoint intact.
  Report a Scrum conflict when the sprint revision has advanced, preserving
  the sprint, its cards and the checkpoint.

- Report the pending History or import operation when it blocks a Scrum
  settings save.

- Block Scrum History undo, redo and restore while a sprint rollover or
  sprint-scoped Scrum import is pending. Shared Chromium coverage verifies
  that restoration leaves settings untouched during rollover and can
  proceed once the pending marker clears.

- Apply stored checklist visibility settings in HTML5 card details. Hidden
  items still count toward completion progress. Board minicards also
  honor both settings when they display a checklist.

- Edit both checklist visibility settings from HTML5 card details and
  record their changes in card History. Shared Chromium coverage checks
  both directions on older checklists with neither setting stored.

- Share Chromium coverage for recording, displaying and restoring list
  WIP limits changed through REST or the board methods.

- Record label additions and removals from the HTML5 card and REST in History,
  with the complete label set before and after each edit. Restore an earlier
  set when all of its labels still belong to the board. Shared Chromium
  coverage verifies multiple labels and restoring a cleared set.

- Record REST card label changes from the validated request so a later
  edit cannot replace the saved label snapshot.

- Record whole member and assignee set replacements from REST card updates
  using the validated request, including cleared sets.

- Record card member changes from HTML5 and REST and assignee changes
  from REST. History shows active board member names and can restore
  earlier member and assignee sets whose users are still active, including
  empty sets that clear the assignments.

- Verify native History undo and redo for setting and clearing card
  received, start and end dates through REST. Restore a selected date
  after a later edit and undo or redo that restore.

- Three shared String Template regex cases passed in macOS WebKit on Weddy
  and WeLite. They cover captures in long finite lazy ranges, long exact
  counts, and nested exact groups on minicards and in card details.

- Look for the ports WebP library on OpenBSD and let the system loader select
  the installed version. Native verification is pending.

- Look for the pkgsrc WebP library on NetBSD. Native verification is pending.

- Probe the OpenBSD ports and NetBSD pkgsrc WebP libraries in the HTTP test
  suite so those systems can exercise WebP decoding and encoding.
- Let the Windows HTTP suite stage a supplied WebP DLL beside each test
  executable and check thumbnail encoding and decoding.
  Launch the view checker using its Windows executable name. Load the source
  WebP DLL in Python so the server copies can be removed after shutdown.
- Add a strict WebP HTTP test mode for verifying installed native codecs. The full
  macOS HTML4 and HTML5 HTTP suite passed with strict mode enabled for both
  SQLite backends. Both verified PNG-to-WebP conversion and a WebP round trip. A standalone codec probe
  also passed recognition and a 1×1 WebP round trip on macOS. The probe now
  carries its own fixture. The Windows cross-build harness can compile and run
  the probe with a supplied DLL and runner.

- Load an optional `libwebp.dll` beside the Windows executable for WebP
  thumbnail decoding and encoding. Native Windows verification is pending.

- Use MuPDF’s `mutool` for PDF attachment indexing when `pdftotext` is
  unavailable, with the same page, input, output and timeout limits.
  Linked and CLI SQLite HTTP suites passed with MuPDF 1.28.7 and no `pdftotext`,
  verifying search after upload and removal of indexed text after deletion.
  On Unix, skip non-executable files on PATH so they cannot mask a usable
  extractor later on PATH or prevent the MuPDF fallback.
  A standalone test checks the fallback arguments, backend precedence,
  the PDF passed to the extractor, and the maximum output size.
  It also verifies that a failed extractor’s partial output is discarded
  and that missing tools produce no indexed text.

- Validate separators in XBM bitmap arrays. Linked SQLite HTTP tests check
  byte and short bitmap previews, malformed input, and original downloads.
  Linked SQLite HTTP tests also verify fallback for extra tokens, unfinished
  comments, and inputs too short for their declared dimensions. Complete
  trailing comments remain supported.
  The HTTP suite verifies detection of generic uppercase .XBM uploads
  and the dimensions of workbook previews.

- Recognize .sunras, .im1, .im8 and .im24 uploads and the image/x-ora-rasf
  media type for Sun raster thumbnails and workbook previews.
  Linked and CLI SQLite HTTP tests verify previews and byte-for-byte downloads.

- Generate thumbnails and workbook previews for indexed and byte-encoded
  Sun raster attachments. Linked and CLI SQLite HTTP tests verify palette
  colors, reject invalid indices and malformed runs, and preserve original downloads.
  Reject compressed files that cannot contain the advertised pixel data
  before allocating the decoded image.
  The CLI SQLite HTTP suite also verifies fallback for this case.
  Linked and CLI SQLite coverage also checks monochrome pixels and an escaped
  grayscale byte in workbook previews.

- Generate attachment thumbnails and workbook previews for uncompressed
  24-bit and 32-bit Sun raster files, including generic uploads with .ras
  or .sun names. The linked and CLI SQLite HTTP suites verify colors,
  fallback for invalid files, and unchanged original downloads.

- Show the minicard description badge for a nonempty stored description,
  including whitespace-only text, when the board enables the badge and
  hides the description text. Verified in shared Chromium coverage.

- Expand more unbounded String Template repeats on short inputs when each
  iteration must consume text. The portable matcher preserves captures and
  greedy or lazy order within the subject-length and memory bounds.
  Shared Chromium coverage checks both matching orders on minicards and
  in card details past the previous expansion limit.

- Expand longer finite regex repeats in the portable String Template matcher
  on short inputs. Tests verify nested lazy ranges with an inner minimum
  greater than one, including suffix and iteration captures.
  Shared Chromium coverage checks both captures in minicards and card details.
  The same budget handles long exact counts inside fixed-width repeated
  groups and preserves captures from their last iteration.
  The shared Chromium case verifies this capture on minicards and in card details.
  The portable matcher also applies that budget to exact counts of nested
  groups and preserves their numbered captures.
  The shared Chromium case verifies both captures in minicards and card details.

- All 15 shared History cases for card and container fields, dependencies,
  voting, and planning poker passed in macOS WebKit on Weddy and WeLite.

- Verify password changes revoke both browser sessions and only the new
  password can sign in. The upstream test passed in macOS Chromium and WebKit.

- Show previous and new vote questions and planning poker estimates in
  card History. Shared Chromium coverage checks both values and voter privacy.

- Show the previous description when it is cleared. Shared Chromium coverage
  checks the transition and restoration of the cleared value.

- Show the previous and new dependency relationships in card History.
  Shared Chromium coverage verifies REST additions, edits and removals.

- Let site admins switch the standup timer and retrospective board action
  on or off for the instance in Admin Panel / Settings / Features.
  All five shared Scrum meeting cases passed in macOS WebKit, covering the
  timer, retrospective board creation, visibility, and settings saves.

- Let board admins configure the standup timer and retrospective action in
  HTML5 Scrum settings. The standup timebox accepts 1–15 minutes per person.

- Create a private Scrum retrospective board from the HTML5 board menu with
  four localized lists in one transaction. Both meeting actions use current
  board and instance settings. All three upstream Chromium meeting cases pass.

- Run a daily standup from the HTML5 board menu. The browser shuffles active
  members, shows each person's timebox and overtime, and reports total time.
  The menu honors stored board and instance switches. The upstream timer
  spec runs against both WeLite and Weddy.

- Set or clear the swimlane color from the board menu and restore it from
  History. The header shows the current color. The native HTTP suite also
  verifies undo and redo for setting, clearing, and restoring a selected
  cleared color after a later edit.

- Verify clearing a card color through REST and restoring the cleared state
  from History in the shared Chromium suite and the native test suite. The
  native suite also verifies undo and redo of the clear.

- Share Chromium tests for REST list and swimlane renames and card and list color
  changes, including scoped History display and restoration.

- Enable History undo and redo for native SQLite stores. The linked
  SQLite HTTP suite checks undoing and redoing card title, description and
  color edits and confirms that a new edit supersedes the redo. It also
  covers due dates, completion, spent time and overtime, plus REST edits to
  list titles, colors, and WIP limits and to swimlane titles.

- Record REST card custom-field value edits in History, and record HTML5
  value edits on native SQLite. Native History can undo, redo, and restore
  the saved values, including undoing the first value on a card.
  Shared Chromium coverage verifies REST undo and redo and restores
  the earlier text from the card History page.

- Keep single-attachment deletions recoverable in native SQLite stores.
  Deleted attachments stay off download routes until restored through card
  History. The native HTTP suite checks the original Unicode filename and
  exact file bytes after restoration.

- Show previous and new card labels in History. WebKit verifies the
  label name when adding and clearing it.

- Show previous and new members, assignees, requesters and assigners in
  card History. WebKit verifies adding and clearing a named assignee.

- Show previous and new comment text in History. Shared WebKit tests
  cover edits from the card and REST, plus restoration and undo/redo.

- Show the source and destination list names and the move reason in card
  History. WebKit verifies the same-board summary, undo and redo.

- Show previous and new received, start, due and end dates in card History.
  WebKit checks the summary when each of the four dates is set, changed or cleared.

- Show previous and new spent hours in History. The shared WebKit test
  checks a fractional value corrected to zero and verifies undo and redo.

- Show previous and new Yes or No states in History for checklist
  completion and visibility, card completion and overtime, and archive
  fields. WebKit verifies checklist summaries and restoration.

- Show previous and new WIP limits in list History, including the limit
  count and the enabled and soft-limit settings. WebKit verifies the
  summary and restoration after REST and board-method edits.

- Show previous and new colors in card, list and swimlane History, using
  a dash for an unset color. WebKit verifies setting, clearing and restoring.

- Show the previous and new card descriptions in History. Shared WebKit
  coverage verifies both values after REST edits and restores the earlier one.

- Show the previous and new card titles in History. The shared WebKit
  fixture verifies REST edits, literal angle brackets and restoration.

- Show the previous and new titles in list and swimlane rename History.
  The shared WebKit suite verifies REST edits and restoration.

- Show the previous and new titles in checklist and checklist item rename
  History. Shared WebKit tests verify card and REST edits and restoration.

- Show the previous and new filenames in attachment rename History.
  The shared WebKit fixture verifies both names after renaming an attachment.

- Show the filename and localized removal or restore state in attachment
  History summaries. WebKit verifies both removal and restore rows, including
  removal rows that retain the filename only in the previous snapshot.

- Undo and redo shared-store attachment restorations from History.
  The shared WebKit test verifies removal, restoration, undo and
  byte-for-byte access after redo in Weddy and WeLite.

- Undo and redo native attachment restorations from History. The native
  HTTP suite verifies that undo hides the attachment and redo restores
  byte-for-byte access to the same file.

- Share Chromium coverage for uploading an attachment, removing it through
  REST, and showing its filename in card History. In shared stores, restore
  the attachment from History and download its original bytes.

- Record REST comment deletions in card History with the original author,
  text, timestamps and reply link. Restore deleted comments from History
  with their original ID and attribution.

- Edit existing comments from the HTML5 card or through REST and record
  text changes in card History. The author or a board administrator can restore an earlier text.

- The shared Chromium History suite passed all 23 cases in both applications.
  It covers card labels, members, assignees and archive state, checklist
  visibility, completion and titles, list WIP limits, and card, list and swimlane
  colors and container titles. Other existing History coverage includes REST
  date changes and clearing, card completion and time tracking.

- Record checklist and item renames made from the card or via REST and restore their
  titles from History. Shared Chromium tests verify both title types.

- Restore both checklist visibility flags from existing History rows and
  record each restoration. Shared Chromium checks cover both flags.

- Record REST checklist completion edits in card History. The shared
  Chromium test restores an earlier REST edit through the History page.

- Record checklist item completion changes from the HTML5 card controls and
  restore them through card History. The shared Chromium test completes an
  item, clears it and restores the recorded completion.

- Share Chromium coverage with Weddy for the History summaries of completed
  checklist items and both checklist visibility settings.

- Share Chromium coverage with Weddy for restoring either card archive state
  from History, checking the archive timestamp and recording each restore.

- Share Chromium coverage with Weddy for Jira imports that preserve comment
  attribution, completed checklist items, card custom fields and labels for
  fix versions without IDs. The two default audit lists now select the same
  194 browser cases, including this shared Jira case. Weddy passed all 194.
  WeLite passed all 195 in a run that also included its older Jira case.

- Use the same title selectors as Weddy for 21 import audit cases, including
  WeKan JSON, Trello ZIP and external workbook imports. The selectors no
  longer depend on source line numbers. All 21 cases passed in Chromium.

- Share Chromium coverage with Weddy for card History summaries that show
  board label names and active member usernames, falling back to the color
  for unnamed labels and to the user ID for missing members.

- Verify Google Cloud Storage attachment and avatar downloads against
  fake-gcs-server through rclone with both SQLite backends. The fixture
  compares exact download bytes and checks the seeded bucket afterward.

- Verify S3 attachment and avatar downloads through rclone against its
  read-only S3 server. The test uses signed requests, compares exact
  download bytes on both SQLite backends, and checks that the bucket
  contents are unchanged.

- Verify Azure Blob attachment and avatar downloads against local Azurite
  through rclone with both SQLite backends. Compare downloaded bytes and
  verify the test container's object names and contents after the requests.

- Verify WebDAV attachment and avatar downloads against a read-only local
  WebDAV server through rclone. Tests cover keys stored as version paths and
  provider metadata, check exact content, and verify storage is unchanged.

- Download WeKan object-storage attachments and avatars through per-site
  rclone remotes. The read-only browser scopes object keys to the configured
  remote and serves a temporary copy. Both SQLite backends verified a
  local rclone alias with FerretDB metadata.

- Compile the WeKan data-reader test harness for Windows x86 and x86-64 with
  linked and CLI SQLite. The HTTP fixture runner recognizes Windows executable
  names, path separators and directory symlinks.

- Verify the read-only data browser path from the database list to a text
  attachment preview in NetSurf 3.10 at 640×480 and 320×480 with JavaScript
  disabled and no cookies.

- Verify read-only data browser navigation in Dillo 3.0.5 at 640×480 and
  320×480. The browser opens the database list, board, card and text
  attachment preview with a URL session and cookies disabled.

- Verify the read-only WeKan data browser under Linux x86-64 QEMU in addition
  to native aarch64. The linked path uses guest SQLite and the CLI path uses
  the host CLI. Fix 32-bit compiler errors in the GridFS chunk and scheduled
  maintenance loops. Windows x86 and x86-64 disk and embedded builds pass
  for both SQLite backends.

- Recover single-database rollback journals in Sandstorm grain ZIP backups.
  SQLite restores the last committed state in a private database copy.
  Both SQLite backends test the ordinary and 8.3 journal filenames.

- Recover committed WAL changes from Sandstorm grain ZIP backups before
  opening the read-only database views. Checkpoint the private database
  copy using the reader's SQLite naming policy. Both backends can recover
  regular and 8.3 WAL names, and refuse WAL files that cannot be recovered.

- Download filesystem attachments and avatars from Sandstorm grain ZIPs.
  The reader resolves filenames from the selected database record inside
  the same open archive and validates each extracted entry before delivery.

- Browse the FerretDB SQLite database in a Sandstorm grain backup ZIP.
  A checkpointed database opens in the existing read-only board and card
  pages from a private temporary copy. Tests cover both SQLite backends,
  access control, and refusal of archives containing WAL sidecars.

- Browse larger WeKan export ZIPs by reading the directory and extracting
  only the manifest and selected attachment. Large attachments use private
  temporary files and are checked against their declared size and CRC before
  download. The manifest remains limited to 32 MiB and the directory to
  4096 entries.

- Show a kanban board for WeKan ZIP exports. Sort swimlanes, lists and cards
  by their exported order, respect list swimlane assignments, and keep
  archived and unplaced cards reachable separately. Oversized layouts and
  exports without usable list data use the summary view.

- Link downloadable attachments from their card in a WeKan export ZIP.
  Resolve explicit archive paths and unique legacy filenames, and keep files
  with ambiguous legacy names available in the board-level archive list.
  Card-scoped download requests verify the attachment belongs to that card.

- Show labels, members, assignees and comment authors on archive card pages.
  Resolve people through the exported profiles when available, using their
  display name or username, and show the recorded ID when no name was exported.

- Open individual cards in the WeKan board export ZIP browser. Card pages
  show the description, swimlane, list, dates, archived state, exported
  custom fields, checklists and comments. Linked and CLI HTTP tests verify
  that comments and checklist items from another card stay out of the view.

- Browse WeKan board export ZIPs directly from configured data roots. The
  Global Admin can read board, swimlane, list and card summaries, and download
  archived attachments without importing or changing the data. The existing
  board import limits apply to archive size and expanded entries.

- Read FerretDB databases with 8.3 sidecar names, including live
  `wekan.wal` and `wekan.shm`, using a matching SQLite build. Count the
  short WAL in database size and refuse mixed or incomplete sidecar sets
  and rollback journals. Linked and CLI tests cover live and stopped
  FerretDB with both filename policies.

- Verify a 2 GiB plus 10 byte GridFS download end to end from FerretDB.
  The reader looks up chunk row IDs before fetching payload batches, avoiding
  repeated collection scans. Both SQLite backends passed size, Content-Length
  and SHA-256 checks with FerretDB live and stopped.

- Remove the signed 32-bit size limit from GridFS downloads. The download
  helper writes the full Content-Length and transfers stream ownership
  before sending the response. The helper sent all bytes of a sparse file
  above 2 GiB on native Linux aarch64. GridFS end-to-end tests passed with
  a file above 64 MiB on both SQLite backends.

- Download GridFS files larger than 64 MiB. Read chunks in bounded batches and
  spool files above 8 MiB to a private temporary file before returning the
  validated download. The portable response limit is 2 GiB minus one byte.
  A FerretDB fixture above the old limit passes an exact-length and SHA-256
  check through linked and CLI SQLite with FerretDB running and stopped.

- Download GridFS avatars up to 64 MiB from the read-only WeKan data browser.
  Read from the selected tenant's avatar bucket and verify that GridFS metadata
  matches the avatar. Linked and CLI SQLite tests cover live and stopped
  FerretDB, exact download bytes, and mismatched bucket and avatar references.

- Download WeKan GridFS attachments up to 64 MiB from the read-only FerretDB
  SQLite browser. Validate file metadata and chunk order and lengths before
  sending the data. Linked and CLI SQLite tests compare downloaded bytes with
  the original upload against live and stopped FerretDB databases.

- List and download filesystem avatars from the read-only WeKan data browser.
  Files stay scoped to the selected tenant's avatar directory and the view
  requires Global Admin access. Linked and CLI SQLite checks pass against
  live and stopped FerretDB databases and the offline fixtures.

- Keep distinct Jira dependency types between the same cards through import
  and re-export, while merging mirrored copies of the same dependency.

- Export ranked cards with Jira Rank values when Scrum is selected, preserving
  relative backlog order and leaving unranked cards without a rank.

- Preserve Jira issue links through import and export. Blocking, duplicate
  and fixing links retain their direction. Import reports links to missing
  issues, and the Dependencies export selection includes links between
  exported cards.

- Include Jira sprint assignments when Scrum is selected for export. Preserve
  sprint names, states, available dates, goals, and original Jira IDs where
  possible. Planned sprint assignments survive re-import.

- Report Jira issues with multiple importable sprint assignments and identify
  the last sprint retained on each card.

- Include Jira comment author display names when People is selected for
  export. Re-import keeps an existing author prefix from being duplicated.

- Report unrecognized Jira sprint values with their issue and field
  locations while preserving valid sprint assignments in the same import.

- Report incomplete Jira comment pages while retaining the comments present
  in the import file.

- Link imported Jira comments to a login-disabled author profile when the
  Jira export identifies the author.

- Preserve paragraph and list boundaries, mentions, emoji text and inline
  link URLs when importing Jira rich text as plain text.

- Preserve a Jira issue's last modification time on re-export with Dates selected.

- Preserve a Jira issue's resolution date on re-export when Dates is selected.

- Import Jira original and remaining time estimates as numeric hour fields.
  Export them as Jira time-tracking seconds when custom fields are selected,
  with explicit zero preserved.

- Import Jira time spent from numeric seconds, including explicit zero,
  and preserve it through Jira re-export with Dates selected.

- Restore direct Jira parent links by issue ID or key. Prefer a direct
  parent over the legacy epic field and report unresolved or circular links.
  Native HTTP tests verify that selecting subtasks preserves the hierarchy
  through Jira export and re-import.

- Keep Jira sprint, LexoRank and epic link data in Scrum planning and card
  relationships without creating duplicate custom fields.

- Resolve Jira epic links to imported parent cards by issue key, even when
  the Jira file also supplies internal issue IDs. Report missing epics and
  circular links in the import recovery report.

- Import future and active Jira sprints as planned Scrum sprints from
  object and legacy string records. Preserve sprint IDs as provenance,
  restore card links, and report active or closed sprints that lack snapshots.

- Import Jira LexoRank as consecutive Scrum backlog positions. Use the
  schema first, fall back to the Rank field name, and preserve file order
  when Jira ranks are equal.

- Map Jira fix versions to Scrum releases and retain their original IDs,
  dates, notes and release state through re-export. Preserve the order of
  each card's version links and deduplicate repeated links. Enable Scrum on
  newly imported boards with releases and retain imported estimate settings.

- Verify shared native People administration using the cookie-free sign-in
  response, which carries its session in the rendered form.

- The shared HTML4 suite expects HTTP 200 for an explicitly selected list
  with a MongoDB ObjectId and checks that the export contains that list
  alone, with no cards or attachments. Mixed edit or save requests still
  reject out-of-scope roots with HTTP 400. See [the updated fixture](https://github.com/wekan/welite/commit/03f705ca854d0aca044191e97290c6544d7171bc).

- Verify REST list-scoped exports against shared storage, including empty
  results for a list ID absent from the board.

- Set the Scrum estimate source to the imported custom field on new Jira
  boards. Save the destination field ID and the selected estimate unit.
  Shared HTTP coverage checks the stored Mongo document, numeric zero on
  Jira re-export and omission of Scrum settings when deselected.

- Detect the Jira story-points field from its schema when exactly one numeric
  field declares the Jira story-points type and there is no explicit mapping.

- Preserve explicitly mapped Jira estimates through import and export.
  Keep the field ID and unit, retain numeric zero, and reject invalid values.

- Preserve Jira status categories on imported lists and in Scrum exports.
  Reject an import when the same status name has conflicting categories.

- Import Jira issue types into card Scrum metadata and preserve them on
  re-export. Reject issue type names that exceed the Scrum text limit.

- Include native SQLite Scrum sprints in Taiga exports when Scrum is selected.
  Preserve imported milestone slugs and scope the export to the current board.

- Preserve valid source Taiga milestone slugs when exporting Scrum sprints
  from shared storage. Keep milestone names and slugs unique within the dump.

- Preserve the source Taiga milestone slug as Scrum sprint provenance.
  Use the milestone name when the dump omits the slug.

- Report Taiga card assignments to unknown milestones and leave those cards
  in the Scrum backlog.

- Resolve Taiga milestones by their first occurrence. Report unnamed,
  duplicate and closed milestones skipped during import.

- Import Taiga story order into Scrum backlog ranks. Equal order values keep
  their order in the source dump.

- Export Scrum backlog ranks as Taiga story order when Scrum is selected.
  Preserve zero and use story reference order when a rank is unavailable.

- Preserve native Taiga client and team requirements, due date reasons,
  task statuses and Iocaine flags through import and export.

- Export the legacy Blocked custom field and its reason as native Taiga
  blocked state when custom fields are selected. The card's blocked state
  takes precedence when set.

- Export Story points using Taiga's native Team role and point scale.
  Resolve named points from the scale on import and preserve explicit zero.

- Include selected custom fields as typed Taiga attributes on epics, stories,
  tasks and issues. Preserve numeric zero and unchecked checkboxes.

- Preserve the original Jira estimate field ID, unit and numeric schema
  when Scrum and custom fields are selected. Chromium covers explicit zero
  and reuse of a field ID in the automatic numbering range.

- Export Jira issue types, status categories and fix versions when Scrum
  is selected. Preserve imported version IDs and release dates.

- Export selected custom fields in Jira issue JSON with a field-name map,
  typed scalar values and resolved dropdown option names.

- Normalize truncated all-board Excel worksheet names and apply Unicode
  case-insensitive duplicate detection.

- Collapse adjacent separators in all-board ZIP filenames so equivalent
  names receive numbered suffixes regardless of case.

- Keep skipped board titles on one line in all-board ZIP export reports.

- Apply the 1,000-board limit to the first distinct valid IDs in an
  explicit all-board export selection. Chromium checks the boundary.

- Checklist and checklist item deadlines follow the Dates selection in
  WeKan JSON and single- and all-board ZIP downloads.

- Checklist item assignees follow the People selection in WeKan JSON and
  single- and all-board ZIP downloads.

- Honor the People selection for card creators in WeKan JSON and single-
  and all-board ZIP downloads.

- Honor the Dates selection for card creation times in WeKan JSON and
  single- and all-board ZIP downloads.

- Fix the API guard audit so adjacent helpers are checked separately and
  document downloads are checked for their download access guard. The full
  native admin and HTTP suite passes.

- Apply the Subtasks field selection to parent links in WeKan JSON,
  single-board ZIP and all-board ZIP exports. Selected subtasks retain
  their parent links and completion marks.

- Honor field selection in single-board and all-board Microsoft Planner
  downloads, including people, dates, checklist details and labels.

- Add Wrike, Teamwork.com, Businessmap and monday.com XLSX links to the
  single-board export menu. The links use the same writers as All Boards.

- Export monday.com workbooks from All Boards with groups, status,
  people, dates, timelines, tags and descriptions.

- Export Businessmap card workbooks from All Boards with columns, lanes,
  colors, tags, dates, owners and selected comments.

- Export Teamwork.com task workbooks from All Boards with task lists,
  nested subtasks, selected descriptions, assignees, dates and tags.

- Export Wrike task workbooks from All Boards, including workflow status,
  swimlane folders, task hierarchy, assignees and dates.

- Add Microsoft Planner to All Boards export. The ZIP contains a Planner
  workbook for each selected exportable board.

- Add Vikunja to All Boards export, with one Vikunja backup ZIP per
  selected board. The shared browser test opens the nested backup.

- Add WeKan JSON, comma- and semicolon-delimited CSV, and TSV to
  the All Boards export menu. Each archive contains one file per board
  and honors the selected fields.

- List every supported external text format in the All Boards export menu.
  The menu and API use the same format definitions.

- Download an Excel workbook from All Boards with a named worksheet per
  selected exportable board. The browser test verifies names, card data,
  and exclusion of boards the requester cannot export.

- Download selected or all exportable boards in a ZIP using the external
  text formats. All Boards offers Markdown, Trello and Obsidian Kanban.
  The browser audit covers the archive and board membership checks.

- Show the localized heading, explanation and board link after an import
  with warnings. The shared Chromium suite covers 66 report locales and
  multiline Unicode Markdown import.

- Export Taiga project JSON with stories, tasks, epics, issues, comments
  and dated Scrum sprints as milestones. The complete shared export-menu
  smoke test verifies the downloads and private-board access.

- Export Jira issue JSON from the board menu with statuses, labels, dates,
  time tracking, people, comments, parent links, dependencies and checklist
  entries. Chromium verifies the menu download and field selection.

- Export OpenProject work package JSON from the board menu with statuses,
  selected dates, people, comments and parent links. Restore comments when
  importing either exported activity arrays or API activity collections.

- Export boards as Focalboard archives with a Kanban view, list statuses,
  labels, due dates, ordered card descriptions and checklist items, and
  comments. The browser audit verifies the menu download and field selection.

- Export boards as Super Productivity backup JSON with projects, Kanban
  panels, subtasks, tags, dates and spent time. Selected checklists are
  included in task notes.

- Export boards as Tasks.org backup JSON with lists, tasks, subtasks,
  checklist entries, tags, comments and dates. The shared Chromium audit
  verifies the menu download and field selection.
- Allow Obsidian Kanban exports with labels deselected.

- Export board lists as a Wrike workflow JSON file from the board menu.
  The export uses completion rules to assign status groups. Chromium checks
  the menu download and access control for private boards.

- Export boards as Obsidian Kanban Markdown, including lane limits, tags,
  selected dates, descriptions and checklist entries. The shared Chromium
  audit verifies the menu download and field selection.

- Export boards as Notion database CSV with selected custom fields.
  Notion CSV import reads exported dates in month/day/year format. The
  shared Chromium audit verifies dates, checkbox values and field selection.

- Export TickTick backup CSV with columns, marked checklist entries,
  dates and recurrence. TickTick import also restores folder and priority
  for the CSV round trip.

- Export ClickUp task CSV with parent and subtask IDs, dates, selected
  custom fields and time spent. ClickUp import restores priority and time
  spent for the CSV round trip.

- Export Redmine issue CSV with a UTF-8 byte order mark, parent links,
  dependencies and selected custom fields. Chromium checks the relations
  and field selection using a board imported from Redmine CSV.

- Export Pivotal Tracker story CSV with states, dates, selected comments
  and tasks. Story points and priority now survive import and export.

- Export Quire project CSV with numbered parent links, selected priorities
  and dates, and separate columns for assignees and tags. Chromium checks
  hierarchy and field selection.

- Export Linear issue CSV with teams, parent issues, dates and custom
  planning fields. Chromium checks field selection and formula escaping.

- Export MeisterTask project CSV with sections, task notes, due dates,
  completed status and selected labels. Chromium verifies the CSV and
  field selection.

- Export Todoist CSV with sections, task priorities and tags, start
  dates and deadlines, unfinished checklist entries and notes. Downloads
  preserve the CSV line endings and quoted fields.

- Export Zenkit JSON with stages, item hierarchy, checklists, comments
  and selected custom fields. Chromium verifies the exported hierarchy
  and that field selection omits deselected data.

- Export Taskwarrior JSON with stable task UUIDs, dates, recurrence,
  annotations, priority and project tags, and blocker dependencies.
  Chromium checks that the export honors the selected fields.

- Reimport GitHub-style issue exports with their creation dates. Asana
  import preserves time spent and accepts sections identified by name.

- Paste Leo outlines to import lists, card descriptions, creation dates
  and checklists. The import page uses WeKan’s localized instructions.
  Chromium verifies the imported fields and refusal of invalid input.

- Export Leo outlines with marked cards and checklist items, linked card
  bodies and card creation timestamps. Chromium checks the outline and
  selected fields through the export menu.

- Export Asana task JSON with sections, dependencies, comments,
  checklist items, custom fields and time spent. Chromium checks that
  the export honors the selected fields.

- Download GitLab issue JSON with labels, people, dates, time spent and
  notes. Selected Scrum sprints and releases become GitLab iterations
  and milestones. Chromium verifies planning, field selection and access.

- Download GitHub, Gitea and Forgejo issue JSON with selected comments,
  people and dates. Chromium verifies all three formats and field selection.

- Export boards as Kanboard JSON, including reciprocal parent and
  dependency links. Chromium checks the links exported from an imported
  board.

- Trello JSON and ZIP can be submitted to the authenticated HTTP import
  endpoint. The Admin Panel import switch blocks both formats. Chromium
  covers the switch, invalid requests, successful HTTP imports of both
  formats and the ZIP attachment round trip.

- Added 21 shared Chromium import cases to the regular audit, including
  Kanri single-board and backup imports, multi-file and ZIP board imports,
  Trello attachment round trips, and CSV, XLSX and text import coverage.

- Export a board as Nextcloud Deck JSON. The shared Chromium audit verifies
  field selection, private board access, and reimport of same-named lists
  and completed cards without a due date.

- Trello member overrides travel with the import form, removing the 8 KiB
  header limit. The shared Chromium audit imports a ZIP with 180 overrides
  and verifies that the mapped user receives no board access.

- Preview members in a Trello JSON or ZIP import and override the matched
  usernames. Invalid selections leave the board uncreated. Imported
  memberships remain inactive.

- Trello import matches existing usernames and preserves other people as
  sign-in-disabled placeholders. Card assignments and comment authors
  retain the imported identities with inactive board memberships.

- Trello ZIP can import several boards in one archive. Each board gets its
  own attachments, even when the source cards and files reuse IDs and names.

- Trello JSON and ZIP imports restore number, checkbox, date and text
  custom values, plus dropdown definitions and selections. The shared
  Chromium test verifies the values against the imported board.

- Trello ZIP export includes the selected card attachments with ID-prefixed
  filenames. Same-named files remain separate, and the Trello import reads
  back those files and legacy ZIPs. Chromium verifies the bytes after reimport.

- Trello JSON exports include selected custom fields as typed card values.
  The shared browser audit checks zero, false, dates, text and administrator
  access to protected fields.

- Export boards as Trello JSON with archived lists and cards, card
  activity dates, members, comments and checklists. The shared Chromium
  audit checks field selection and private board access.

- Export a board as Kanri JSON with separate same-named columns, completed
  due dates, card colors, accessible tag colors and checklist tasks. The
  shared Chromium audit checks field selection and private board access.

- Export a board as Nullboard .nbx with a stable board ID, empty and
  same-named lists, raw notes and selected descriptions and checklists.
  The shared Chromium audit checks private board access.

- Org mode exports write selected custom fields as properties, resolving
  multiselect option names and preserving zero and false. The shared export
  audit covers administrator access to protected fields.

- Export boards as Org mode outlines with planning dates, repeating deadlines,
  labels, notes and checklist headings. The shared Chromium audit covers field
  selection and private board access.

- Export boards as todo.txt with list names, projects, contexts, priorities and
  task dates. Completed lists use the completed-task syntax. The shared
  Chromium test covers field selection, archived cards and access checks.

- Export boards as OPML outlines with empty lists, card notes, creation dates,
  categories and nested checklists. The selector controls which card details
  appear. Shared Chromium checks cover escaping, completed items and private
  board access.

- Export a board from the HTML5 menu as Markdown task lists. The field
  selector controls descriptions, labels, dates and checklist items. The
  shared browser test also verifies that private board downloads require access.

- Chromium reruns confirm 18 existing import cases for Kanri, Nullboard,
  Obsidian Kanban, MeisterTask, Linear, TickTick, ClickUp, Pivotal Tracker,
  Redmine, Tasks.org, Quire, Super Productivity, monday.com, Wrike,
  Teamwork.com and Businessmap.

- Taiga project dumps import stories, tasks, epics and issues, with comments,
  custom fields, relationships, blocked status and planned sprints. Hawaiian
  import instructions are verified for all 22 HTML5 formats in the audit.

- Plane imports project exports as cards, with projects as swimlanes and
  states as lists. Dates, people, labels, issue relationships, comments and
  custom fields are mapped, and ZIPs may hold exports from multiple projects.

- Notion imports database CSVs and Markdown/CSV export archives. It prefers
  the full database over a view export and pairs row pages with their Markdown
  bodies, keeping lists, labels, dates, people and checkbox fields.

- Export a board as a Vikunja ZIP. Swimlanes become projects, lists become
  kanban buckets, and tasks carry dates, assignments, labels, comments,
  checklists and parent links.

- Vikunja ZIP and JSON imports preserve buckets, tasks, dates, labels,
  checklists, comments, parent links and supported dependencies. The importer
  refuses archives missing data.json and reports skipped attachments.

- Export a board as a Microsoft Planner workbook from the export menu. The
  Tasks sheet includes buckets, dates, assignments, labels and checklist totals.

- Microsoft Planner workbooks import task buckets, dates, assignments,
  labels, checklists and progress fields. The report explains ambiguous
  dates and checklist totals that do not identify which items are complete.

- Excel import uses localized WeKan export headers and creates one board per
  eligible worksheet in a single transaction. The preview lists skipped
  sheets, and the import preserves cached formula results and mapped dates.

- CSV and TSV import offers a localized column mapping step for pasted or
  uploaded data. It preserves multiline Unicode cells, accepts a list name
  when the file omits the list column, and rejects invalid mappings before
  creating a board.

- Kanboard task links import as parent relationships and dependencies,
  deduplicating mirrored links and reporting links to tasks outside the export.
  Numeric IDs work for Kanboard tasks, columns, swimlanes and categories.

- The Board Settings menu saves the localized inactivity archive setting
  when it changes. Clearing the field or entering an out-of-range value
  turns the setting off.

- Inactivity archiving saves the board setting and archives qualifying card
  groups through single SQLite transactions. The hourly job writes activity
  with the archive update and handles repeat runs without duplicate activity.

- Archive and restore a swimlane and its affected cards and template lists
  in one SQLite transaction. The CLI backend now preserves the same archive
  boundaries as linked SQLite, including cards archived separately.

- Imports with warnings save the Recovery entry in the same transaction as
  the board on both standalone SQLite and shared stores. The importing user
  can reopen the report, and administrators can see the entry in Recovery.

- Todoist project CSV imports sections, task descriptions, labels, priority
  and calendar dates. Subtasks become checklist items and notes become comments.

- Focalboard board.jsonl imports lists, labels, dates, custom fields, card
  descriptions, checklists and comments. The report identifies unsupported
  records and content blocks.

- Org outlines import headings as lists and cards, retaining task state,
  priorities, tags, planning dates, notes and checklists. Import instructions
  use WeKan’s translations and the Hawaiian instructions pass the shared audit.

- Import forms display the format instructions from WeKan’s translation
  catalogs. The shared Playwright audit verifies 17 of those forms in Hawaiian.

- Taskwarrior JSON arrays and line exports import tasks with lists, tags,
  dates, annotations as comments and card dependencies. The import report
  lists skipped tasks and unsupported attributes.

- todo.txt imports tasks into lists with project, context and priority labels,
  plus creation, threshold, due and completion dates. Invalid due and threshold
  dates are reported.

- OPML outlines import lists, card notes, grouped checklists and completed items.
  The import report lists skipped list notes, URL attributes and branches deeper
  than 64 levels.

- Businessmap workbooks import columns, swimlanes, deadlines, priorities,
  colors, tags, comments and parent-child links.

- Teamwork.com workbooks import task lists, due dates, tags, priorities,
  estimated hours, completion and subtask hierarchy.

- Wrike workbooks import folders, workflow names, custom statuses, dates,
  task dependencies, duration and priority.

- monday.com workbooks import board groups, status lists, people, due dates,
  tags and updates as card comments.

- Nullboard NBX imports lists and notes with separate titles and descriptions.
  Raw notes retain a label, and the report lists collapsed notes imported expanded.

- MeisterTask project CSV imports sections, task notes, dates, tags and
  completion or archive state.

- Obsidian Kanban Markdown imports list limits, card notes, tags, due dates
  and completed cards. Obsidian metadata blocks stay out of card text.

- Quire project CSV imports status lists, task hierarchy, tags, dates and
  priority values.

- Linear issue CSV imports teams as swimlanes, status lists, labels,
  priorities and parent issue links.

- TickTick backup CSV imports lists, columns, tags and due dates. Checklist
  rows retain their text and completion state.

- ClickUp task CSV imports lists as swimlanes and retains statuses,
  descriptions, tags, due dates and subtask links.

- Super Productivity backups import projects as swimlanes and preserve task
  states, tags, notes, dates, time spent and subtask links.

- Tasks.org backups import calendar lists, task notes, tags, priorities,
  due and completion dates, and subtask links.

- Redmine issues CSV imports statuses, trackers, parent tasks, dates,
  priorities, estimates and issue relations. Reciprocal relations are imported once.

- Pivotal Tracker stories CSV imports workflow states, labels, dates,
  requesters, named comments and task completion.

- Trello ZIP boards import card comments, checklists and bundled attachments.
  The shared browser test verifies attachment bytes through download and a
  WeKan JSON export and reimport.

- The import menu accepts pasted WeKan JSON exports. Cards retain their
  original creation dates and receive a valid date when the export lacks one.

- Markdown files and ZIPs of Markdown boards can be imported together. Each
  board gets its own result and link, and a failed file does not stop the others.

- Kanri backups import as one board with a swimlane per project or as
  separate boards. The split import commits all boards together.

- A single Kanri JSON board imports with columns, card colors, descriptions,
  due dates, tags and checklist task states.

- Deck imports report skipped sharing rules, deleted records, and attachments.
  Shared stores retain a Recovery event visible to site administrators and
  let the importer retrieve their own recent report.

- Jira JSON imports issues by status, converts rich-text documents to text,
  and preserves dates, labels, comments, custom values and subtask completion.

- Zenkit JSON and API entry imports preserve stages, cards, parent links,
  checklist completion, custom values, and embedded comments with authors.

- OpenProject JSON imports work packages by status, preserving dates, spent
  and estimated hours, progress, custom fields, and named comment authors.
  Parent work packages and dependencies link to cards in the same import.

- Asana JSON imports sections, tasks, dates, tags, subtasks, custom-field
  values, and comments with author names.

- GitHub, GitLab, Gitea and Forgejo issue JSON imports preserve issue text,
  state, due dates, labels, source links and embedded comments.

- Nextcloud Deck JSON imports live cards, stacks, labels, dates, and comments
  with their original author names. Trashed cards and stacks are skipped.

- The Kanboard import form uses the authenticated importBoard method. Invalid
  JSON stays on the form, and documents of the wrong shape return the shared
  invalid-import-format error. All three of these shared Kanboard cases pass.

- Kanboard imports keep named card and comment authors as sign-in-disabled
  accounts and record imported comment activity. The shared browser test also
  covers checklist completion, card fields and label preservation.

- The board import menu accepts pasted Kanboard JSON. The importer maps
  lists, swimlanes, tasks, dates, labels and subtasks into WeLite. The shared
  Chromium fixture verifies the imported card and its visible content.

- Restore Scrum card metadata and board settings from a selected History
  row and record the restoration with a link to its source. Shared
  Chromium coverage restores an earlier card backlog rank after a later
  edit. It also verifies board settings restoration, read-only refusal,
  and unchanged data when a historical sprint reference is missing.

- Record Scrum card metadata and board settings in History, with before
  and after snapshots. Undo and redo update metadata and the History row
  in one transaction. Shared Chromium coverage checks sprint moves and
  card visibility settings in both directions.

- Capture the first Scrum observation of each UTC day for active sprints
  when daily history is read and in the maintenance pass every fifteen
  minutes. Use the sprint's original estimate and completion settings.
  Later reads preserve the first observation. Native board exports include
  the captured observations.

- Read stored Scrum daily observations and export the same totals in Excel
  and PDF. Reports use the latest 366 observations in chronological order
  and scope card totals to the reader's assignments. Shared Chromium
  coverage verifies the truncation indicator and assigned-card totals.

- Export a selected closed Scrum sprint as Excel or PDF. Velocity and
  single-sprint reports read snapshots from native SQLite and shared stores.
  Reports include planned working days and the estimate and completion
  settings. Shared Chromium coverage verifies assigned-card scope.

- Close an active Scrum sprint with a final snapshot and report totals.
  Unfinished open cards can roll into another planned sprint, and all
  affected cards retain their previous sprint membership. WeLite commits
  the snapshot, sprint and card moves in one SQLite transaction. Repeating
  the same close returns the saved result without moving cards again.

- Cancel planned or active Scrum sprints with a reason. Cancellation
  preserves the initial card snapshot and is included in the board
  export. Shared Chromium coverage checks that behaviour and rejects
  missing reasons, stale revisions, and repeat cancellation.

- Start a planned Scrum sprint and save its initial card estimates and
  completion states. The snapshot and sprint revision are written together.
  Shared Chromium coverage verifies that later edits leave the snapshot
  unchanged and that archived cards are omitted.

- Create and edit planned sprints, releases, and events through the Scrum
  methods. Updates check record revisions, dates, and board references.
  Shared Chromium and native HTTP tests verify persistence and stale
  updates. Native JSON exports include the saved events.

- Edit visible Scrum fields on a card, including sprint, releases, work
  item type, acceptance criteria and backlog rank. Sprint moves retain
  prior sprint membership. Shared Chromium coverage checks saving through
  the card editor and rejecting stale revisions.

- Display Scrum values on cards and minicards according to each side's
  Card Settings. Sprint and release references show their names on the
  current board, and minicards have the work item type badge. Chromium
  coverage checks independent visibility, multiple releases, zero rank,
  and literal acceptance criteria.

- Board administrators can save Scrum settings through `scrum.configure`.
  The Card Settings panes save their Scrum visibility choices independently.
  Shared Chromium coverage verifies the saved choices and rejects stale
  revisions, invalid values, estimate changes during active sprints, and
  writes by read-only members.

- Board ZIP and multi-board WeKan ZIP exports include the same Scrum
  transfer data as board JSON. Shared Chromium coverage compares the
  transfer, scope and omitted-field behavior across formats.

- Board JSON exports include Scrum sprints, releases, events and daily
  observations. Scoped exports retain snapshot rows and event follow-ups
  for exported cards, recalculate snapshot totals and report omitted
  references. A shared Chromium fixture checks full and card-scoped JSON
  exports, including separately stored snapshot rows.

- Scrum velocity exports closed-sprint snapshot totals as PDF and Excel.
  A shared Chromium test checks totals for assigned-only readers when sprint
  snapshot rows are stored separately. Assigned-only members receive totals
  for their visible cards. All 11
  shared export access tests pass. Shared Chromium coverage also confirms that
  assigned-only private members cannot download unrestricted board exports
  or PDF and Excel exports of cards outside their assignments.
  The shared Scrum export spec now also checks the private-board JSON
  export refusal in the default WeLite browser suite.

- Burndown and burnup data can be exported as PDF and Excel. These whole-board
  charts require unrestricted board read access.

- Cards moved between boards retain general Scrum fields and link to uniquely
  named eligible sprints and releases on the destination board. Old sprint
  history and backlog rank are removed, and the Scrum revision advances.

- Minicards have a personal fold control. Folded cards still work as drag
  sources and destinations for mixed selections. All 18 shared structural
  selection browser cases pass in WeLite.

- Swimlanes can move with their lists and cards. Cross-board moves copy
  shared lists for the cards that need them and leave an open lane on the
  source board. The shared Chromium test covers a lane with selected descendants.

- Lists can move between swimlanes and boards alongside independently
  selected cards and checklists. Cards inside a selected list keep their
  list and move with it. The shared cross-board Chromium test covers this.

- Cards, checklists, and loose items can move together in one transaction.
  The shared move-dialog test covers positioning a card on another board
  while placing a selected checklist on the destination card.

- Selected checklists and loose items can move together. A list-only
  destination creates one card for them, and items already inside a selected
  checklist move with their checklist once. Shared Chromium coverage exercises
  the method and dragging with and without handles.

- Card-only selections can move between boards. Comments, checklists, items,
  and attachment references move with the cards. Destination card numbers,
  labels matched by name, and board membership are applied in the same transaction.
  A destination administrator can carry over missing named labels with their colors.

- Selected cards can move together within a board, before or after a
  destination card. The move checks hard list limits and commits as one transaction.

- Minicards display checklists configured to appear there. Their checklists and
  items can be selected directly on the board, and checklist folds persist.

- Multi-selection shows checkboxes for swimlanes, lists, cards, and checklists
  and items in the open card. Selections remain checked when opening a card.

- Move a mixed selection of lists, swimlanes, cards and checklists from the
  selection sidebar. The dialog updates its destination fields when their
  parent changes and lets editors select a before or after position. The
  shared Chromium suite checks cross-board moves, drag and drop, nested
  selections and refusal of invalid or read-only moves.

- The structural move endpoint lists destination boards and filters swimlanes,
  lists, cards, checklists and checklist items by the chosen destination.
  Assigned-only members see only their assigned cards and their contents.

- Checklist items can be dragged between checklists on the same card.
  A shared Chromium test covers dropping into an empty checklist.
  Clicking the board canvas closes the card opened by the current route
  unless text inside the card is selected. A shared browser test covers both paths.

- Board and member History have a group filter, including archive and
  removal entries. The filter stays selected when paging or restoring.

- History uses saved document titles, comment text and attachment filenames
  in lifecycle summaries. Rows without saved text keep their status label.
  History renders label and active board-member names in card field
  lists and keeps the saved ID if a name is unavailable.
  Scrum history shows saved sprint and release details and names removed
  records from their previous snapshot.
  Rule history shows all saved triggers and actions, including those of
  deleted rules.

- The card archive and unarchive REST routes record the previous and new
  archive status in the board’s lifecycle history.
  Card archive status supports undo, redo and Restore from History.
  The general REST card update and the board’s single and multi-card
  archive actions also record successful state transitions.
  The archive sidebar records each card restored by Restore or Restore all.
  Rule actions also record card archive and unarchive transitions.
  REST list archive and unarchive and archive-sidebar list and swimlane
  restores record the container’s archive status in lifecycle history.
  List and swimlane archive states support Undo, Redo and Restore.
  The swimlane menu archives the swimlane and its active cards. The
  archive sidebar restores cards from that archive operation and keeps
  previously archived cards in the archive. Each transition is recorded.
  Template swimlanes also archive and restore their lists and record
  each list transition.
  Undo and Redo now replay new swimlane archive batches with all cards
  and lists changed by the operation, retaining their individual History
  entries. A changed batch member prevents partial replay.
  REST template-list archiving and unarchiving also record the resulting
  card archive transitions as individual history entries.
  Undo and Redo replay new template-list archive batches with the cards
  changed by each operation.
  The regular browser test list runs Weddy’s shared regression for both
  archive and unarchive history.
  The hourly shared-store scheduler honors the board’s inactivity archive
  setting and records the resulting card transitions in History.
  Board admins can set or clear the inactivity threshold in Board Settings.
  Inactivity archiving follows nested subtasks on boards the scheduled
  actor can edit and records each transition on the card’s own board.
  Subtasks shared by multiple parents are left in place.

- The Time view and its PDF and Excel exports show hours by assignee and
  card, mark overtime cards, and show the signed total time until open
  cards are due. The board view applies its card filter to these totals.

- The Time report method returns corrections grouped by author, hours by
  card and assignee, and the sum of time until open cards are due. The
  regular WeKan browser test list covers the English correction workflow,
  including the report after card deletion.

- REST card deletion keeps the card title, list and swimlane in the board’s
  lifecycle history. The Time view and its PDF and Excel exports use the
  retained delete activity to show the title on earlier corrections.

- The board’s Time view shows total hours and a correction ledger with
  the author, delta and updated hours. Assigned-only members see the
  total for their visible cards. The Time export menu downloads the
  total and correction ledger as PDF or Excel.

- The Move Card dialog saves the move reason and records one position
  change for a move within the board. History shows the saved reason with
  the destination list name on the same board, or its saved ID. Undo and
  redo replay the saved list,
  swimlane, sort position and reason. The shared move-history browser test
  runs in the regular WeLite and Weddy test lists. REST card moves within
  a board also save the optional move reason on the card and in History.

- Member Settings links to the signed-in member’s own History across
  readable boards, with search and pagination. Members can restore their
  own supported rows on boards where they have permission, and return to
  the same search and page. Member History links and forms keep only the
  parameters used by that view. List and swimlane History also include
  older rows that identify the container as the changed entity. REST list
  and swimlane title changes can be undone, redone and restored from their
  scoped History views. REST list color edits also support undo, redo
  and restoration. Shared list and swimlane color snapshots can replay
  an explicit null as no color.

- REST card color edits are recorded in the board's History Title group
  and can be undone, redone or restored. Undo and redo check the current
  field value and board scope again inside the write transaction. Card
  and subtask completion changes are recorded as Boolean values in the
  Dates group and support undo, redo and restore. History rows show the
  localized card color and due completion labels and values. The Title
  and Dates filters still include those rows. List and swimlane color
  history rows show the translated entity labels and color names. Card
  date rows use the translated Received, Start, Due and End labels. Time
  rows identify hours and show overtime as a translated Yes or No.
  Checklist history displays the translated visibility settings and item
  completion, with Yes or No values. List WIP history shows the limit
  and whether it is enabled and soft. REST WIP edits record one compound
  History entry when any of those settings changes, retaining a previously
  stored fractional limit in the before value. Board admins can undo,
  redo and restore all three WIP settings together. The board’s list WIP
  controls also record compound snapshots. Shared History can replay a first WIP
  limit with no previous snapshot or with omitted default settings.
  Restoring a partial snapshot records the defaults actually applied. The
  restore row uses the values from the guarded write and its input. Card position history shows the saved
  move reason and the destination list title when it belongs to the row’s
  board. A missing title or reason falls back to the destination ID when
  neither is available. History displays
  archive states and identifies deletion and restoration. Rule rows show
  the title, trigger, action and enabled, disabled or removed state. Scrum
  rows received from shared history show record names or IDs, states,
  metadata and removals. Multivalue changes display comma-separated items,
  with string values shown without JSON quotes. Document summaries skip
  empty titles and use the saved description, text or name. The History
  restore checkboxes distinguish supported card fields from other fields
  in the same group. REST overtime changes are recorded as Boolean
  values and support undo, redo and restore. REST spent-time corrections
  accept nonnegative hours and support the same history operations.
  Their previous-value snapshots read SQLite REAL values at full precision.
  REST corrections and history replay preserve double precision in the
  shared store. The FerretDB integration suite checks exact REAL writes
  through both the insert and update projections. REST edits to received,
  start, due and end dates now share the date editor’s History recording.
  Date clears from the shared store show a dash even when the row has no
  new snapshot. Undo and redo accept absent date snapshots from shared
  history. Date display and replay validate marked timestamps as whole
  milliseconds. Display handles dates before 1970.

- Download WeKan JSON from the HTML5 board menu with attachment bytes or
  metadata only. The board menu and JSON API can omit archived cards,
  lists, swimlanes and their related records. Both Chromium archive cases
  run in the regular WeLite and Weddy test lists. Swimlane, list, card
  and checklist menus offer scoped JSON with field selection. Filtered JSON
  exports read attachment files only for the selected records. JSON and
  ZIP field selection recognizes individual keys, preserving the full
  export when none are recognized. ZIP import returns HTTP 400 for invalid
  collection types encountered during field filtering. Filtered exports
  keep user records referenced by the remaining data, including board
  members and authors, and omit users referenced only by excluded fields.
  Selecting Subtasks preserves their completion state even when Dates are
  excluded, including when a subtask also appears in the main cards array.
  The Dates selection also controls creation and modification timestamps on
  lists, swimlanes, custom field definitions, checklists, checklist items,
  comments and activities in board JSON and the single-board and all-board ZIP downloads.
  Dates controls the last edit and activity timestamps in JSON and ZIP,
  and native board imports restore both timestamps when supplied. Board
  imports also restore card stickers and locations, including legacy single
  location fields, when the selected data includes them. Imports restore
  the selected voting and Planning Poker settings, deadlines and estimates.
  Individual ballots require an explicit source-to-destination user mapping.
  Native SQLite exports include card dependencies in JSON and ZIP when
  selected, with the target, type, color and icon. Only dependencies on
  cards included in the download are retained. They export stickers,
  locations, voting and Planning Poker under their regular field names
  so the selected field groups apply to those values. The People field
  group also includes card members and assignees from native SQLite.
  It controls author IDs on comment, activity and attachment records in
  native JSON and ZIP; the records themselves use their own selections. The
  Labels group includes the board’s label definitions and card label IDs,
  even when some board labels have yet to be used. Custom Fields includes
  native card values and the board’s field definitions with dropdown
  options, including definitions that have no card values yet. A native
  ZIP round trip restores dropdown values and keeps archived and completed
  subtasks intact when SQLite exports their flags as 0 or 1. List collapse
  settings also round-trip, including explicitly expanded lists and lists
  that use the default state. Imports retain valid creation and modification
  timestamps on lists, swimlanes and newly imported boards. Custom field
  definitions keep their sort values and valid timestamps on import. The
  Sort field group controls sort values for cards, lists, swimlanes, checklists and
  checklist items in JSON and ZIP. Imports use file order when a sort value is absent. The Board field group controls
  the board description, member list and timestamps in JSON and ZIP. The
  title stays in the export so it can still be imported.
  The Board selection also carries the board color and card display settings. New boards
  restore recognized switches and aging thresholds from JSON or ZIP.
  Native ZIP imports apply the same field selection as native downloads,
  including checklist deadlines and completion timestamps, container
  timestamps and parent links. Dates also covers card, list and swimlane
  archive timestamps and list and swimlane update timestamps. Those values
  are restored when supplied on import.
  Checklist item assignments survive import when the assignee is the
  importer or maps to an active member of the destination board.

- Download a board or individual card as PDF from the Export menu. PDF uses
  the card layout, supports selected fields and scopes, and includes image
  previews from local attachments. Embedded builds bundle GNU Unifont
  15.0.05 for Basic Multilingual Plane text and subset it for each export.
  Disk builds use the adjacent `unifont.gz` copied by the build scripts.
  Without either font source, exports use standard PDF fonts and WinAnsi. Set `WELITE_PDF_TTF` to a TrueType font
  path to embed the subset needed for text covered by that font. PDF line
  wrapping keeps UTF-16 surrogate pairs together, so an unsupported
  supplementary character at a wrap boundary produces one fallback glyph
  with the default font. When the configured TrueType file cannot be
  loaded, PDF export uses the standard fonts. The PDF also records the
  original supplementary text with ActualText when its visible glyph
  falls back to a question mark. Embedded and disk builds now include
  Unifont Upper to render covered supplementary characters alongside
  ordinary text. The PDF carries the original supplementary text in
  both its ToUnicode map and ActualText spans. PDF.js extracts the
  original Japanese text and supplementary characters from the map.
  WeLite repairs Free Pascal subsets that counted missing hinting tables
  in their directory. HTTP regression checks both embedded fonts’ offsets,
  glyph location lengths and checksums.

- The shared Chromium manifest now selects the six implemented export
  access checks by full title. Alongside the board and card Excel and
  CSV/TSV specs, 17 export cases pass in both WeLite and Weddy.

- Excel card layouts embed uncompressed 1-, 4-, 8-, 16-, 24- and 32-bit BMP attachments
  as PNG previews, including the `image/x-ms-bmp` MIME type. The reserved
  bits in 16- and 32-bit BI_RGB images do not affect opacity. Indexed
  previews reject incomplete palettes and invalid color indexes.
  BI_BITFIELDS BMP previews support 16- and 32-bit RGB masks and reject
  incomplete, overlapping or noncontiguous masks. BMP V4 and V5 previews
  also preserve alpha when the header declares a valid alpha mask.
  Legacy BMP CORE headers support indexed palettes and 24-bit pixels.
  BMP RLE4 and RLE8 previews support encoded and literal runs, with
  row and palette bounds checks. Excel layouts
  also support Netpbm bitmap, graymap and pixmap attachments within the
  thumbnail limits. HTTP
  tests cover text and binary encodings for all three formats, plus
  oversized dimensions and an invalid sample range. Uncompressed and run-length encoded
  15-, 16-, 24- and 32-bit truecolor TGA attachments render as PNG,
  preserving 16-bit and 32-bit images’ declared alpha. HTTP tests cover both MIME spellings and reject truncated data
  and oversized runs. Raw and RLE grayscale TGA previews support both 8-bit
  luminance and 16-bit luminance with alpha. Indexed TGA previews accept
  8- and 16-bit palette indices, including palettes with nonzero origins.
  Truncated palettes and out-of-range indices are rejected. On Linux, TIFF renders as PNG when
  libtiff provides per-allocation and cumulative memory limits. HTTP tests
  verify embedded uncompressed and Deflate-compressed TIFF previews,
  including the `image/x-tiff` MIME type. A truncated TIFF is skipped.
  QOI attachments also render as PNG, including per-pixel alpha. The
  decoder checks dimensions, pixel counts and the end marker. The card
  gallery, minicard covers and board backgrounds use thumbnails for QOI
  and other supported formats. The original file remains downloadable.
  ICO attachments with embedded PNG images also render in HTTP thumbnails
  and Excel previews. The decoder selects the largest matching PNG entry
  and checks its bounds within the icon file. Bitmap-backed ICO entries
  also render, with embedded alpha or the legacy transparency mask.
  PCX thumbnails and Excel previews support packed and planar images with
  up to 16 header palette colors, 8-bit indexed images and 24-bit planar RGB.
  The decoder bounds scanline runs and palette data. Preview format detection accepts mixed-case MIME types and parameters.

- Export one card to Excel from Card Actions with selectable fields. The
  download route checks that the card belongs to the requested board and list.

- Download the board as an Excel workbook. Card details presents each card
  as labeled values, and the table layout puts one card on each row. Both
  use the selected field groups from the Export menu. The API can limit
  either layout to a swimlane, list, card, or the card containing a checklist.
  Both layouts wrap long values and style headings. The table freezes its
  header row, and the card layout gives values a wider column. Selecting
  Activity adds a worksheet with comments on the exported cards. The Export
  menu now offers Board and Activities for Excel. Board includes the whole
  board’s description, members and timestamps in the card layout or on a
  separate Board worksheet in the table layout. In the card layout, each
  card can include its checklists with item completion, comments, and
  attachment names. A checklist scope includes only that checklist. The
  card layout also shows same-board subtasks with their completion state,
  and includes the comment author and creation time when available.
  Planning Poker exports the question and estimate. Stickers export their
  names, and locations export their names, addresses and coordinates.
  Attachments include file type, byte size, upload time and uploader when
  available. Dependencies identify live cards on the same board and show
  their relationship type. The card layout groups cards under swimlane and
  list headings in board order, including empty swimlanes and lists. Swimlane and list exports start at that
  level, and a card scope omits the group headings. The card layout uses
  A4 portrait printing with page breaks between card blocks. Local PNG,
  JPEG, BMP, and supported GIF and WebP attachments get inline thumbnails when
  Attachments is selected in the card layout.

- Export a whole board as a WeKan ZIP from the board menu. The archive
  stores wekan.json and local attachment files separately, with duplicate
  filenames numbered. The API also supports metadata-only ZIP downloads.
  JSON and ZIP include attachment size and available timestamps. ZIP import
  preserves the attachment timestamp when the file is included. JSON
  imports also accept metadata-only exports and skip attachments without
  file contents. A ZIP that names a missing attachment file is rejected
  before the destination board is created. The Attachments field group
  also controls card cover references. ZIP import reconnects the cover
  to the new attachment ID when the file is present.
  This selection also controls attached card links in native JSON and ZIP
  exports and selective ZIP imports. Exports keep links only to cards
  included in the download, including selected subtasks.
  The ZIP API can also scope the archive to a swimlane, list, card or
  checklist and filter optional fields. It retains the selected cards'
  containers and includes file bytes only for the exported attachments.
  Swimlane, list, card and checklist menus offer the scoped ZIP, Excel and
  PDF downloads with field selection. The board menu also offers a ZIP
  without archived cards, lists, swimlanes or their attachment files. The
  archive filter recognizes SQLite numeric flags and JSON Boolean flags. HTTP
  coverage checks that excluding archived containers also excludes their
  otherwise active cards from both JSON and ZIP. ZIP
  exports carry the selected cards’ same-board subtasks in the WeKan
  subtaskItems section and respect field and archive selection. Board JSON
  import also restores this section, remaps all imported parents, and
  preserves completion without duplicating a card already in the main list.
  A scoped export drops parent links whose cards are outside the download.
  The board import API also accepts the ZIP directly and restores its
  attachment files, including distinct files that share a display name.
  Import board in the HTML5 header uploads the archive and opens the
  newly created board. The ZIP API can also append a board archive to an
  existing board, retaining the destination settings and assigning new
  card numbers. It does not import source board automation into the
  destination. The board menu offers the same ZIP upload into the current
  board and refreshes it after import. The ZIP API accepts a destination
  swimlane and places the imported swimlanes immediately after it. A ZIP
  without swimlanes places its lists and cards in the destination swimlane.
  A destination list places imported lists directly after it without adding
  swimlanes. A ZIP containing cards without lists uses the destination list.
  A destination card places imported cards immediately after it in the
  same list and swimlane, even when the ZIP includes lists and swimlanes.

- The board Export menu downloads comma- or semicolon-separated CSV, TSV
  and iCalendar. CSV and TSV honor the selected column groups on public
  and private boards. Spreadsheet formula prefixes in text are escaped.

- Export a board’s dated cards as an iCalendar feed. Public boards support
  subscriptions without a token. Private boards require a full board member.
  Archived, deleted and linked cards are excluded.

- Record custom-field edits in shared-store History. Restoring a snapshot
  uses its date metadata to preserve BSON dates and date-looking text.
  The same nested-date History spec runs in WeLite and Weddy.

- Open History for a single list or swimlane from the board. Search,
  contributor, pagination and restore requests retain that scope.

- Open History in a pop-over from the board or card menu. Search, page,
  filter by contributor and restore selected changes without leaving the
  board. The same links still open the standalone History page in a new tab.
  A board refresh after restoring a row leaves the next History window open.

- Card date edits from the date picker appear in History. Undo, redo and
  selected-row restore preserve the stored instant and BSON date type.

- History shows translated change groups, formatted timestamps and date
  values, and readable numeric, text and document details. Search and
  contributor controls wrap on narrow screens.

- Restore a deleted list from History together with the cards deleted in
  the same operation. Cards deleted separately stay deleted.

- Restore selected card title, description and rule history rows from the
  History page. The form returns to the same search, contributor and page.
  Rule changes also support undo and redo. The Rules HTTP test checks both
  operations and their board permission checks.

- Open the shared-store History view from the board or card menu. Browse
  authorized history rows by contributor, search and page. The six shared
  History scope tests and the board History navigation test pass in Chromium.

- Board Settings appends new custom fields and saves the order set by mouse
  or keyboard. Open cards follow that order. Turning on Show on Card adds
  the field to existing cards while preserving their values.

- Render title-change activities with the board’s text display settings on
  cards and in the sidebar. The sidebar restores its expanded activities
  after a board refresh. Three shared activity viewer tests passed in Chromium.

- Drag items to reorder them within a checklist. The server saves the order
  shown by the drop placeholder, with or without desktop drag handles.

- Assign a checklist item to an active board member or clear its assignee.
  The picker highlights the current assignee and the card shows their name.

- Edit checklist and item titles in place on the open card, using the same
  inline forms as Weddy. Delete a single item from its editor after confirming
  the removal. Other items stay on the checklist.

- Apply the member’s saved calendar and first weekday to card dates and date
  pickers when the page opens. WeLite now runs the same complete calendar
  display, Today marker, date-format and Change Settings specs as Weddy.

- Set, edit or clear deadlines for checklists and individual checklist items
  with the same calendar as Weddy. The board’s checklist due-date setting
  controls display and edits. The eight shared WeKan checklist tests and an
  item deadline round trip passed in Chromium.

- Play the optional checklist chime when an item is checked off. The
  member's Change Settings preference applies immediately and after reload.

- Board admins can create, edit, enable, disable and remove WIP limit
  groups in Board Settings. Pick lists individually with the mouse or
  keyboard, or select the lists of a swimlane together. Member list headers
  show the combined count and highlight when the group exceeds its limit.
  The highlighted group is advisory, and per-list limits govern adding cards.

- Multi Board Calendar shows dated cards from active board memberships in
  one read-only view, with each event prefixed by its board name. It respects
  card access, the current filters and the member's calendar preferences.
  The shared WebKit fixture verifies events from two member boards,
  excludes an unrelated board's events, and checks that events cannot be dragged.

- Open Calendar Mode from Board View for week and month grids of due
  cards. Each day shows the cards in list and card order, with labels
  and full titles. Switching board views preserves the current filters.

- Open Calendar from Board View to see card dates with the current filter
  applied. Select a day to create a card due on that day. The title editor
  uses the member's Submit on Enter preference. All 26 editor shortcut tests
  now run against both Weddy and WeLite. Calendar assets come from
  Weddy's bundled FullCalendar and use DOS 8.3 filenames.

- Mark subtasks done or undone on the parent card. The section reports the
  completed and total counts and shows the state read-only to viewers.
  A subtask with multiple parents appears under each, with one shared status.
  Linked subtasks read and update the original card's status according to
  the viewer's permissions on that card.
- Add and open subtasks from the card's Subtasks section. The title editor
  follows the member's Submit on Enter setting in both modes. Optionally
  copy the parent's current labels when creating a subtask.

- Run 28 more of WeKan's Chromium tests from Weddy's list. Coverage
  includes board membership and rendering, card voting and watching,
  Rules workflows and Wrike import and export. The list also now checks
  disabling Submit on Enter from Member Settings without a reload.

- Inspect global search with `debug:selector`, `debug:projection`, or
  `debug:all`. The diagnostics show the parsed filters and sort or the
  result fields and pagination, according to the selected mode.

- Search readable custom-field values on archived boards in an explicit
  archive search. Admin-only values remain visible to board admins only.

- Include archived boards in explicit archive searches. Archived hits open
  a read-only card preview with the title and description. Search and preview
  both require active board membership and respect assigned-only access.

- Scope Search All Boards text to descriptions, readable custom fields,
  live attachment filenames, or checklist and checklist-item titles. The
  search instructions show the operators in the selected language.

- Find exact card numbers with the localized `number:` operator. The
  `org:` and `team:` filters match active board assignments by display name
  or ID, and recognize group short names in the shared store.

- Set the number of Search All Boards results per page with the localized
  `limit:` operator. The page size carries through next and previous links.

- Filter Search All Boards by archived or all cards, open or ended cards,
  and public or private boards. Within active boards, archive searches
  include cards in archived lists and swimlanes.

- Sort Search All Boards results by due, created or modified date, in either
  direction. The selected order applies across boards and result pages.

- Step to a board-search match even when the active filter hides it or its
  list is closed. Search shows the selected card on the board and temporarily
  opens the relevant swimlane and list. Closing Search restores the original
  view and leaves the saved filters and folds intact.

- Search All Boards accepts numeric day ranges for due dates, creation and
  modification. The search instructions describe these filters using the
  selected language. Signed day offsets and the localized week, month,
  quarter and year filters are also available. Named periods use the start
  of the following period as their upper bound.

- Open board Search from the header. Search matches the titles of loaded
  lists and cards. On mobile, Back closes the sidebar and returns directly
  to the board, including after a board refresh.
- Step through matched cards with Enter, Shift+Enter or the Previous and
  Next buttons. The sidebar shows the position, and the board scrolls to
  and highlights the selected card.
- Open a matching card from its minicard in the search sidebar. Search
  results are excluded from board dragging and multi-selection.
- Search the board's stored cards by title, description, comments and
  checklist text. Results include matching cards outside the rendered canvas
  and follow the viewer's board and assigned-card permissions.
- Find cards by readable custom-field text and exact number or currency
  values, including search terms with a decimal comma. Admin-only field
  values contribute matches only for viewers who can read them.
- Match text already indexed by WeKan for live attachments in a shared
  store. Board Search and the text filter check that each index entry still
  belongs to an attachment on the matching card and board.
- Index UTF-8 plain-text card attachments up to 64 KiB on upload. The
  attachment and its search entry are registered together. Shared stores
  write WeKan's document preview collection, and native stores keep a local
  index.
- Index the first 2 MiB of UTF-8 plain text, CSV, TSV, Markdown and JSON
  uploads. Strip the UTF-8 byte-order mark and collapse whitespace so phrases
  can match across line breaks and tabs.
- Decode BOM-marked UTF-16LE and UTF-16BE text attachments for the same
  index, including characters represented by surrogate pairs.
- Search All Boards uses the same text search across the signed-in user's
  active board memberships. The page links to matching cards and shows 25
  results at a time.
- Move a card to another list in its current swimlane from Search All
  Boards. The move uses the card's existing write and destination checks
  and returns to the same search query and page.
- Search All Boards accepts one title, board, list, or swimlane operator,
  or the overdue predicate for due dates. It recognizes the operator names
  in the viewer's locale and in English.
- Combine supported operators with each other and with free text. Repeated
  operators match any of their values. Different operators and the free
  text must all match. Quote operator values that contain spaces.
- Filter by the presence or absence of attachments, checklists,
  descriptions, start/due/end dates, assignees and members. An expandable
  help section shows the supported operators in the viewer's language.
- Search specifically in card comments or match labels by name or color.
  The label operator also accepts the `#` shorthand.
- Search for card members, assignees, or creators by username. `user` and
  its `@` shorthand match a card member or assignee. `me` selects the
  signed-in user.

## HTML5 minicards

- Admin Panel Appearance can show or hide per-card list titles on minicards
  and forecasts on cards. Open boards apply the changes as they are saved.
- Admin Panel Appearance can show or hide the minicard menu and collapse
  caret site-wide. Open boards update as soon as the settings are saved.
- Toggle minicard controls from Board Settings with the keyboard. Labels
  and custom fields widen when the menu is hidden, and open boards reflect
  site-wide control settings as they change.
- Keep desktop minicard controls alongside the title. Description badges
  sit below the title, and hiding the controls frees their space for text.
- Run all upstream requester and assigner badge checks, including a picked
  requester and a typed assigner displayed on the same minicard.
- Check and uncheck items on editable minicards with the keyboard or mouse.
  Checklist progress updates on the board without opening the card.
- Drag checklist items between minicards in different lists or swimlanes
  on the same board. The drop saves the destination checklist and position.
  The full upstream browser spec also covers creating and checking items
  in the card editor before reordering them on the minicard.
- Reorder items directly on a minicard checklist. Drag the item or its
  handle, according to the desktop drag-handle preference. The order
  is saved and remains after reloading the board.
- Show checklist progress on minicards. Hidden items still count, and
  folding a checklist keeps its progress visible.
- Show checklist previews and counts on linked minicards when the viewer
  can read the source card. Each link keeps its own checklist fold state
  across page reloads.
- Apply the shared card-date styling to minicard dates. The Chromium suite
  checks due-date badge width with English and Persian profile settings.
- Render unchecked custom-field checkboxes on minicards. Chromium also
  verifies that zero is visible and empty and whitespace-only fields are hidden.
- Show picked requesters alongside the free-text requester on a minicard,
  in their saved order. Resolve active board members only and use initials
  when there is no local avatar.
- Show the Markdown description preview with an optional heading when the
  board enables description text. Otherwise the description badge follows
  its own setting. Locations use their name or address, with a fallback to
  the legacy location. HTTP checks cover these modes, the free-text requester
  and the last-activity timestamp.
- Show the optional finished/total checklist item badge in the board's
  configured minicard section order. An empty checklist shows `0/0`, and a
  nonempty set of fully checked items gets the finished style. The badge is
  off by default.

## HTML5 card attachments

- Honor JPEG EXIF orientation in thumbnails, including attachments stored
  with the legacy `image/pjpeg` MIME type.
- On Linux with `libgif.so.7`, preview the first frame of GIF attachments
  in the card gallery and Excel exports.

- Preview uncompressed 24-bit BMP attachments in the gallery and on
  minicard covers. The decoder checks image dimensions and row lengths
  before reading pixels.
- Decode WebP attachments and encode WebP thumbnails with the optional
  libwebp library. Linux and FreeBSD use `libwebp.so.7`. The macOS loader
  looks for `libwebp.7.dylib`, including the standard Homebrew prefixes.
  PNG and JPEG attachments still produce PNG previews without libwebp.
  The view HTTP suite checks WebP decode and encode on Linux and on macOS
  ARM64. The macOS run passed with linked and CLI SQLite. The Excel
  HTTP test checks PNG pixels embedded from a lossless WebP attachment
  and verifies that a truncated WebP produces no preview.
- Serve 512-pixel previews of PNG and JPEG card attachments through the
  existing attachment access checks. The gallery and raster minicard covers
  request previews. Unsupported raster decoders and failed conversions fall
  back to the original. SVG uses its sanitized original route.
- Rename attachments in the open card using the same storage operation as
  HTML4. The rename changes the displayed and downloaded filename, retains
  the existing extension, and leaves the stored file bytes intact.

## HTML5 card comments and checklists

- Preserve checklist and item names in completion activity after checklist
  deletion. Space toggles focused editable checklist items. The shared browser
  suite checks retained activity and exact inline timestamps.

- Render Markdown in card comments, checklist titles and checklist items
  with the same viewer and plain-text settings as card descriptions. The
  API continues to return the stored Markdown source.

## Shared storage tests

- Resume a staged Scrum import from the Sprints or Product Backlog view
  as a board admin. Recovery checks the saved plan and current records,
  finishes the remaining writes in one transaction, and clears the import
  markers. A diverged target preserves the plan and all board data.

- Explain why Scrum edits, History replay and report downloads are
  unavailable during an incomplete import. Refresh the Sprints view to
  restore its editing controls after the import marker is cleared. Both
  shared Chromium tests pass, including a checkpoint before any sprint exists.

- Localize the Scrum import preview for an existing board and keep the
  release list on cards assigned to a single release. The shared Chromium
  spec checks preview, matching, unmatched cards and repeat imports in
  seven languages.

- Import Scrum planning with a native WeKan board export in the same
  transaction as the board. Remap sprint, release, card, list and estimate
  field references, preserve observation timestamps and zero estimates,
  and show the transfer’s omitted references. Invalid Scrum data leaves
  no imported board.

- Enable the shared Scrum read-only browser check. A read-only member can
  load Scrum data repeatedly and view the sprint picker without editing
  controls or losing their session.

- Move standalone lists and their cards through the HTML5 method. Across
  boards, a moved list keeps its Scrum category with a fresh revision,
  while a same-named destination list keeps its own category and revision.
  The full shared container-move spec passes in Chromium.

- Preserve a list’s Scrum category with a fresh revision when moving its
  swimlane to another board. A same-named destination list keeps its own
  category and revision and receives the moved cards. Both shared Chromium
  swimlane cases pass.

- Duplicate boards through the HTML5 method with remapped Scrum planning
  and snapshot rows. Copies can omit Scrum or omit cards. A structure-only
  copy marks incomplete snapshots in the Velocity table, and copied lists
  get fresh sync credential identities.

- Refuse a pending Scrum History replay when a card revision has moved
  beyond the checkpoint, even if its Scrum values match. The shared browser
  test verifies that repeated attempts preserve the card and the checkpoint.

- Keep undo and redo from selecting another History row while a shared
  Scrum operation is pending. A newer edit that supersedes a pending redo
  produces a Scrum conflict and preserves the pending operation and the
  newer edit. The shared Chromium test verifies repeated refusals.

- Persist keyed Scrum undo and redo results in the shared SQLite store. A
  retry after a lost reply returns the saved result, and a request that
  found an empty stack or an ordinary edit cannot select later Scrum work.
  The shared Chromium tests also verify the keyboard fallback for ordinary
  History edits.

- Undo and redo a Scrum sprint close and all of its card moves together.
  The shared Chromium checks also cover conflicting metadata, planning
  record creation, referenced releases and administrator-only restoration.

- Open Scrum-filtered board History from the Scrum views. Board admins
  can select and restore Scrum entries in the popup. The shared Chromium
  test verifies that restoring a sprint entry records its source row.

- Localize the Scrum product backlog instructions, estimate heading and
  pagination controls. The shared Chromium spec checks the first 100
  rows and loading the remaining rows in Sesotho, English and Hawaiian.

- Refresh the Scrum product backlog from its toolbar. The shared Chromium
  spec verifies stable ordering for equal ranks, release assignment undo
  and redo, and clearing an explicit zero backlog rank.

- Explain missing days and unknown estimates in the daily Scrum report.
  Download the selected sprint’s scoped Excel and PDF reports using the
  signed-in browser session. Excel stores the scope notices on a Notes
  sheet and PDF includes each observation’s exact UTC timestamp. The full
  shared daily history spec passes in Chromium.

- Run the full shared Scrum copy spec in Chromium. It verifies list
  categories, fresh copy revisions, and the planning references kept
  when a swimlane is copied within the same board.

- Run the full shared native Scrum export spec in Chromium. It checks
  the exported Scrum records, snapshot scope, selected fields, and the
  refusal to export a private board to assigned-only members.

- Fix HTML5 script initialization so the Board View menu and Scrum release
  and event editors respond to user actions. The shared Chromium test
  verifies edits, retained follow-up cards and undo.

- The HTML5 browser runner finds the companion FerretDB build and a system
  Free Pascal compiler when the sandbox toolchain is absent. Failed builds
  clean up their temporary work directories.

- Verify that a running FerretDB (`10635f841e`) discovers a database newly
  provisioned through WeLite HTTP. Update the bootstrap sign-in and native
  registration checks in `tests/shrhttp.py` to use cookie-free form navigation.
  The linked SQLite run passes these checks and proceeds through board import.
- Verify that the public HTML4 board renders imported named and hexadecimal
  card colors around its navigation forms, reveals subtasks on request, and
  reflects a REST sort update on subsequent requests.
- Exercise the HTML4 webhook settings after cookie-free sign-in, including
  localized errors, board access checks and webhook creation, editing and
  deletion. The linked SQLite run passes these HTTP checks.

## 2026-11-26 The HTML5 view for modern browsers

- Serve two views on one backend: modern browsers (Chromium 90+, Firefox 90+,
  Safari 14+) get the HTML5 view, Weddy's pages - WeKan's own markup, class
  names, CSS and script - and IBrowse, NetSurf, Dillo, old and unknown
  browsers the HTML4 view as before (`src/wlview.pas`).
- Add the HTML4/HTML5 toggle to the top header of both views, made like
  WeKan's mobile/desktop toggle. `?ui=html4` or `?ui=html5` switches and is
  kept in a `welite-ui` cookie where the browser keeps cookies. The toggle
  from the HTML4 view carries its session into the HTML5 view, and the HTML4
  view uses that session again after the toggle back.
- Render Weddy's sign-in form, All Boards with its Starred and Remaining
  sections, the board with its swimlanes, lists and minicards, the opened
  card's details and "Board not found" from WeLite's data, with the same
  queries and access checks as the HTML4 view (`src/wlh5.pas`). Weddy's
  static files are in `public/static/` under 8.3 names.
- Sign in to the HTML5 view with WeKan's `meteor_login_token` cookie: a WeLite
  session, or a Meteor login token of a shared store. Log Out revokes it.
- Run WeKan's own Playwright tests against the HTML5 view with
  `bash tests/wkui/run.sh`: FerretDB makes the shared store, WeKan's
  `helpers/db.js` seeds it, WeLite serves it, and the specs listed in
  `tests/wkui/specs.txt` run in Chromium. All 7 listed pass: a board loads
  and renders its lists, a member sees the board in All Boards and a
  non-member gets "Board not found", a minicard opens the card's details,
  which are not maximized and close again.
- Add a card in the HTML5 view: the list header's "+", the list menu's
  Add card to top or bottom of list, and Weddy's composer, posting to
  `/b/:id/cards`. The card is added with the REST API's own checks and writes
  (`CreateViewCard` in `src/wlapi.pas`), first or last in its list. Three more
  of WeKan's tests pass: add to top, add to bottom, and a minicard title that
  opens the card.
- Answer weddy.js's `callAsync` at `POST /_methods/<name>`, WeKan's Meteor
  methods by the same names, as Meteor answers them: `{"result": ...}`, or
  `{"error", "reason"}` - 401 when not signed in, 404 for a method WeLite has
  not got. The first is `toggleCardMaximized`, the user's own full-screen
  card (`users.profile.cardMaximized`), and the card's maximize and minimize
  buttons. Two more of WeKan's tests pass.
- Rename a card in the HTML5 view: its title's editor posts to
  `/b/:id/cards/:cardId/title`, checked as the REST API checks a card's title
  (`RenameViewCard`). One more of WeKan's tests passes.
- Run two more of WeKan's tests: a card's description shows when it opens,
  and a card added from the bottom of a list appears. 15 pass.
- Show a card's checklists in the HTML5 view, with their progress and items,
  and add a checklist, add an item, check or uncheck it, and delete a
  checklist with its items and only its items - by the section's forms and
  by WeKan's own `/checklists/remove` method - with the REST API's checks
  (`CreateViewChecklist`, `AddViewChecklistItem`, `ToggleViewChecklistItem`,
  `DeleteViewChecklist`). The 7 checklist tests of WeKan's `12-checklists`
  run against it and pass, none of them by finding the section missing. 22
  pass in all.
- Show a card's comments in the HTML5 view, with who wrote them and when,
  and comment on a card with WeKan's comment capability
  (`BoardCanComment`, models/lib/boardRoleCapabilities.js in WeKan): Comment
  only may comment, No comments, Read only and non-members may not. Two more
  of WeKan's tests pass, 24 in all.
- Add a list in the HTML5 view: the swimlane's Add list form at the end of
  the lists, the "+" beside a list's header, and WeKan's `createListAfter`
  method, sorted as WeKan sorts a list added after another
  (`CreateViewList`). The header has WeKan's notifications toggle, so
  weddy.js reads the signed-in user at `GET /api/user` and checks the
  session at `/_session` with the cookie alone; the cookie opens no other
  REST route. WeKan's `#6865` test opens the form, but it also expects
  Escape to close it, and the form to stay open after a list is added. WeLite's
  own `public/static/welite.js` closes it on Escape, as WeKan's EscapeActions;
  weddy.js closes it after adding, so the test is not listed.
- Show a card's members in the HTML5 view and put a board member on the card
  or take them off from WeKan's members pop-over, with the REST API's member
  checks and its join/unjoin activity (`ToggleViewCardMember`, sharing
  `CardAssignmentSql` with the REST route). Show Requested By and Assigned
  By where the board shows them, Edit when set and Add when empty, and
  change them (`SetViewCardPerson`); edit the description
  (`SetViewCardDescription`). A Worker may change neither, as in WeKan.
  `welite.js` opens and closes the Requested By and Assigned By forms, which
  weddy.js leaves alone. All 6 tests of WeKan's `16-card-members-description`
  pass, none by finding the section missing; 28 pass in all.
- Show a card's labels in the HTML5 view, put one of the board's labels on
  the card or take it off from WeKan's labels pop-over
  (`ToggleViewCardLabel`), and create a label from it as a board admin with
  the checks and write of `PUT /api/boards/:id/labels`, which now share
  `BoardLabelPermission` and `WriteBoardLabel`. Three more of WeKan's tests
  pass, 31 in all.
- Show a card's Received, Start, Due and End in the HTML5 view where the
  board uses them, as a badge or a "+", and set or clear them from Weddy's
  date picker (`SetViewCardDate`): by whoever may change the card but a
  Worker, a four-digit year, with WeKan's `a-<field>` activity and its old
  value (timingChangeActivity.js). Six more of WeKan's tests pass, 37 in all.
- Show the minicard's labels, dates and members in the HTML5 view where Card
  Settings shows them on the minicard (`allows*OnMinicard`). A minicard's
  date opens the date picker for whoever may set it, as WeKan's minicard
  dates do (Weddy's are badges only), so one more of WeKan's tests passes,
  38 in all.
- Add a swimlane in the HTML5 view below or above the one whose "+" opened
  WeKan's swimlaneAddPopup, sorted between it and its neighbour as WeKan's
  titleSortIndexes (`CreateViewSwimlane`), and fold a swimlane for its user
  only with WeKan's `setSwimlaneCollapsedState` (`SetViewProfileFold`: ids
  only as keys, as assertSafeMapKey, on a board the user may read). Five of
  WeKan's `13-swimlanes` tests pass, 43 in all; "adding a new swimlane"
  looks for a link Weddy's and WeLite's pop-over do not have, so the add is
  verified by `tests/view.py`.
- Show a card's custom fields in the HTML5 view, for whoever may change the
  card on a board that uses them: each field the REST API's field policy lets
  the user see, with its cardCustomField-* editor - text, number, currency
  (123,45 is 123.45), checkbox (its square saves at once), date (the date
  picker), dropdown, multi-select and string template - and the section's
  picker that puts a field on the card or takes it off, creates a field of
  the board (`CreateViewCustomField`, sharing `WriteBoardField` with
  `POST /api/boards/:id/custom-fields`), and the user's own layout
  (`toggleCustomFieldsGrid`). Writes go through the field policy and
  `SaveCardFieldValue` (`SetViewCardField`). Six more of WeKan's tests pass,
  49 in all.
- Show a card's attachments in the HTML5 view as WeKan's attachmentGallery,
  upload one from cardAttachmentsPopup (multipart, stored as the HTML4 view's
  upload stores it) and delete one, and serve them at WeKan's
  `/cdn/storage/attachments/:id[/original/:name]` to a signed-in user who may
  read the board: only a raster image is shown inline, everything else -
  HTML and SVG among them - comes as a download with `nosniff`, and
  `?download=` always does. Five more of WeKan's tests pass, 54 in all.
- Add the card's menu to the HTML5 view (cardDetailsActionsPopup): copy the
  card's link, move it to another list or swimlane of its board with WeKan's
  moveCard activity (`MoveViewCard`), copy it - here or to another board the
  user may change, with its own title - as the REST API copies one
  (`CopyViewCard`), and archive it (`ArchiveViewCard`); and the card's list
  picker. weddy.js reads another board's swimlanes and lists at
  `GET /b/:id/places`. Eight more of WeKan's tests pass, 62 in all.
- Add the board's header and sidebar to the HTML5 view: the board admin
  renames the board from its title in the top header (boardChangeTitlePopup;
  `RenameBoard`, which `PUT /api/boards/:id/title` now shares), the user stars
  it (WeKan's `toggleBoardStar`), and the sidebar - opened from the header's
  hamburger - has the board's members, the board menu and its Archived Items:
  the archived cards, lists and swimlanes, each restored by whoever may change
  the board (`RestoreViewItem`). The member menu opens All Boards' Archive,
  `/allboards/archive`, the archived boards the user is a member of. Eight
  more of WeKan's tests pass, 70 in all.
- Add the card's vote, Planning Poker and watch, and the board's watch, to
  the HTML5 view, with WeKan's rules: an active board member - or anybody who
  can see the board, when the vote or Planning Poker allows non-members -
  votes until the end date (showVotingButtons, `cards.vote`: the other side
  moves the vote, the same side again takes it back) and plays one card of
  the deck (`cards.pokerVote`), on a board that allows Planning Poker;
  whoever can see the board watches a card - an assigned-only member only a
  card assigned to them - and chooses watching, tracking or muted for the
  board (`watch`, muted being no watcher at all). weddy.js's `setLanguage`
  sets the user's language, and the HTML5 view now reads that language for a
  viewer signed in with WeKan's own login token too. All of WeKan's spec 14
  passes.
- Add the Filter to the HTML5 view: the board header's Filter button - on,
  with its reset, while a filter is - and the sidebar's card text and label
  filters (WeKan's client/lib/filter.js, Weddy's board_filter.go). The card
  text is matched in titles, descriptions, comments, checklists and their
  items, case-insensitive; labels are any or every chosen one, or no label,
  and an excluded label always wins. Only the board's own labels filter, and
  the filter is the board drawn for the viewer, never an access check. The
  key filter-card-text-label is copied from WeKan's catalogs. 212 of WeKan's
  tests pass, all of those listed.
- Add Sort Cards to the HTML5 view, as WeKan's cardsSortPopup and Weddy's
  board_sort.go: due date (cards without one first), title, newest or oldest
  first, votes (positive minus negative) and the board's label order (cards
  without a label last), kept in the board's URL beside the filter, with
  Sort is on and its reset while an order is. A display order only: no
  card's sort changes, and ties keep the manual order. weddy.js is Weddy's
  again, with its Sort Cards; sort-by-votes and sort-by-label-order are
  copied from WeKan's catalogs. 213 of WeKan's tests pass.
- Add WeKan's header to the HTML5 view's board: Home, the toggle beside it
  that hides the header's icons for the session, and the board's title, in
  that order, then the mobile/desktop toggle - WeKan's setMobileMode, kept in
  localStorage's wekan-mobile-mode and the user's profile.mobileMode, chosen
  by a narrow or touch screen until the user chooses. weddy.js and wekan.css
  are Weddy's again, with the toggles and the glyphs of the header's new
  icons. WeKan's mobile layout itself (body.mobile-mode) is still to come.
  214 of WeKan's tests pass.
- Add the sidebar's members to the HTML5 view, as WeKan's membersWidget,
  addMemberPopup, memberPopup and removeMemberPopup: a board admin searches
  users by username, full name or address (`GET /b/:id/members/search`),
  adds one and removes one - never oneself - through the same checks and
  writes as `POST /api/boards/:boardId/members/:userId/add` and `/remove`
  (`ChangeBoardMembership`, which those REST routes now share).
- Move a card with `PUT /api/boards/:boardId/lists/:listId/cards/:cardId`
  and a `listId` or `swimlaneId` in the body (#6423), within its board, with
  WeKan's moveCard activity; a list of another board is refused.
- WeKan's spec 01 and spec 40 pass whole, and the HTML5 view's board and card
  are right-to-left in Arabic and Urdu. 225 of WeKan's tests pass.
- Add WeKan's viewer to the HTML5 view (`src/wlmd.pas`): a card's title on
  its minicard and in its details, and its description, are Markdown -
  paragraphs, headings, quotes, lists, fenced code, strong, emphasis, strike,
  code and links, bare http(s) addresses too. Every character is escaped
  first, so HTML a user wrote stays text, and a link goes only to an http,
  https or mailto address or a path of this site. `tests/markdown.py` checks
  17 texts, the attacks among them, and that each tag in the output is the
  viewer's own.
- Add attachmentActionsPopup to the HTML5 view: an image attached to a card
  is its cover on the minicard, or the board's background for a board
  admin, and off again by the same button; only the board's own raster
  image attachments, by their address, are ever used.
- Fold a list per user and per swimlane (#6712, WeKan's
  setListCollapsedState into profile.collapsedLists), kept after a reload.
- Fix the minicard query in a shared store: LiveAttachmentSQL names the
  attachments table unaliased, and a test now fails on any query that
  aliases it beside LiveAttachmentSQL. 227 of WeKan's tests pass.
- Add Admin Panel / People to the HTML5 view (`/people`, `/admin/people`),
  as WeKan's peopleBody and editUserPopup and Weddy's people.pug: a site
  admin edits a user's username, full name, initials, address, admin and
  access and sets a new password, switches Admin and Active in the table,
  and makes a user with WeKan's setCreateUser. One's own admin and access
  are not one's own to take away; a new password or access taken away signs
  the user out everywhere. The member menu has the Admin Panel for a site
  admin.
- Show a refused sign-in in the HTML5 view as its own form again, with
  WeKan's error and the typed username, and give the password field
  WeKan's visibility button. 236 of WeKan's tests pass.
- Add the HTML5 view's sign-up form (Weddy's signup.pug): username,
  address and the password twice, each with its visibility button. The
  address is kept as the account's email, one account's only; the form shows
  its errors with what was typed, and a new account is signed in with the
  login cookie. WeKan's spec 05 passes whole: 237 of WeKan's tests pass.
- Add the activities to the HTML5 view, as WeKan's activities.jade and
  Weddy's activities.go: the card's, opened by their heading, and the
  board's in the sidebar for a board admin, put on the page when opened -
  newest first, each its member and WeKan's sentence in the reader's
  language, every name in it escaped. 238 of WeKan's tests pass.
- Add the minicard's assignees (an avatar each, their initials), its newest
  three comments on lines of their own, and "Mark as complete" for whoever
  may change the card, as the board's Card Settings show them (WeKan's
  getMinicardFlag; Weddy's minicard_badges.go). A test fails on any
  WideString case function, which needs a widestring manager the server is
  not linked with. 240 of WeKan's tests pass.
- Add the user's own list widths to the HTML5 view (#5729, #6465): the same
  width for every list of a board (WeKan's setFixedListWidthEnabled and
  setFixedListWidth, 200 to 1000, 220 until one is set) and a list's personal
  width while the board allows them (applyListWidthToStorage), drawn for
  that user only. A profile map key is never an object's own key
  (`__proto__`, `constructor`, `prototype`), as WeKan's assertSafeMapKey
  refuses them. 242 of WeKan's tests pass.
- Add Member Settings' Edit Profile to the HTML5 view (editProfilePopup):
  one's own full name and initials, and the username and address where
  Admin Panel's accounts-allowUserNameChange and accounts-allowEmailChange
  allow changing them - for a site admin always - with WeKan's setUsername
  and setEmail, a taken name or address refused and a new address
  unverified. A shared store's accountSettings are read for the switches;
  `tests/wkui/run.sh` makes them as WeKan's collectionBootstrap does. 243 of
  WeKan's tests pass.
- Add Multi-Selection to the HTML5 view: the board header's button, a
  list's Select all cards, and the sidebar's Move selection to Archive, with
  WeKan's archiveSelectedCards - every card of the selection checked before
  the first is archived (on the board, not archived yet, an assigned-only
  member's only when assigned to them, GHSA-6xqf-jh8x-4wxc). 247 of WeKan's
  tests pass.
- Add the board's visibility to the HTML5 view (boardVisibilityList): a
  board admin makes it private, visible to signed-in users or public. An
  instance board (#3249) is read by every enabled, signed-in user of the
  instance and changed only by its members, as WeKan's
  readableWithoutMembership - in the access rules every view and the REST
  API share.
- Add WeKan's password policy (passwordPolicy.js): the minimum length from
  a shared store's settings.loginOptions or PASSWORD_MIN_LENGTH (8 without
  one), enforced when passwordMinLengthEnforce or
  PASSWORD_MIN_LENGTH_ENFORCE says so, and never more than 512 characters.
  Sign-up refuses a shorter password in both views, the HTML5 form carries
  the minimum, and getPasswordPolicy answers signed out. `tests/wkui/run.sh`
  makes the site settings document WeKan makes at startup. 249 of WeKan's
  tests pass.
- Add markdown-it-emoji's shortcodes (`:thumbsup:` is 👍, never inside code)
  and Admin Panel's text display to the HTML5 view's viewer: with
  renderLinksAsPlainText no link is drawn, with alwaysShowCodeAsText the
  source itself is shown, for the minicard's and the card's title, the
  description and the card's list picker. The emoji table is generated from
  markdown-it-emoji 3.1.0's full set (MIT) by `releases/genemoji.py`.
  258 of WeKan's tests pass.
- Answer WeKan's updateListSort and the lists collection's own update in the
  HTML5 view (#5462, #5997): a list's sort and swimlane, by whoever may
  change its board - a read-only or comment-only member is refused with
  WeKan's permission-denied, and the collection update with its 403 "Access
  denied" - and only sort, swimlaneId and the time stamps, a swimlane of the
  same board. 259 of WeKan's tests pass.
- Answer an address's verification link in the HTML5 view (#1426, Meteor's
  Accounts.verifyEmail): `/verify-email/<token>` with a token of the
  account, not older than 30 days, marks the address verified, uses the
  token up and signs the account in with WeKan's own login token - unless it
  needs a second factor, which a link cannot give. A used, unknown or too
  old token goes to sign-in and changes nothing. 261 of WeKan's tests pass.
- Add board invitations to the HTML5 view (sidebar.jade): an invited user
  accepts (WeKan's acceptInvite) or declines (quitBoard) from the board's
  sidebar. Only a user holding an invitation is (re)activated (#4730); the
  users collection's own update is refused with WeKan's 403, so nobody
  forges an invitation (InviteProfileBleed). A test fails on a transaction
  begun or committed in an Exec of its own, which the CLI backend runs as a
  process of its own. 264 of WeKan's tests pass.
- Add notifications to the HTML5 view: a comment writes WeKan's addComment
  activity and puts it into each recipient's profile.notifications, once,
  as WeKan's boardNotificationRecipients.js chooses them - those who take
  part in the card and the board's watchers, or those it mentions (@name,
  @"a name", @board_members, @card_members...), only active members who
  watch or track the board or watch the list or the card (#6658), never the
  author unless they mention themselves. A list's watchers are read from a
  shared store's lists document. The header's bell shows them unread, from
  `/api/user`. 267 of WeKan's tests pass.
- Add the comment editor's @ mention menu to the HTML5 view (editor.js,
  #6704): typing @ and part of an active board member's username or full
  name, in any case, opens `.textcomplete-dropdown` on top of the card; a
  click, Enter or Tab writes "@username (Full Name) " and Enter does not send
  the comment. The members come with the textarea as escaped JSON, and the
  menu writes them as text. 269 of WeKan's tests pass.
- Add the notifications drawer's list to the HTML5 view (notificationsDrawer,
  as Weddy's): the user's notifications newest first, each the activity's
  act-* sentence in the user's language with its board, its actor and its
  names in bold and the card a link to it, only of boards the user may
  still read, and an entry scheduled for later (#5171 showAt) not before
  its time. The tray grouping - the member's, the board's or Admin Panel's -
  puts one card's or one board's entries in one row (#5171). Its menu marks
  all read or deletes all, after the confirmation in the user's language.
  271 of WeKan's tests pass.
- Notify of a card's other activities as of its comments (WeKan's
  prepareActivityNotification): moved, archived, deleted, and a member or
  an assignee put on it or taken off - the member it is about takes part,
  and one just put on it is told (#5833, unless NOTIFY_ON_ASSIGN=false),
  still only when watching or tracking (#6658). Nothing when Admin Panel
  turned notifications off (#5820), and nothing from a change that wrote no
  activity.
- Let the tray mark the user's own notification read or unread and remove
  it through the users collection's update, as WeKan's allow rule does; any
  other write of the notification list is refused and recorded in Admin
  Panel / Problems as TrayBleed, and every other account write is refused
  as before. 272 of WeKan's tests pass.
- Add Member Settings' Change Password to the HTML5 view (changePasswordPopup,
  `/profile/password`): the password now and the new one twice, within the
  password policy; the password now is checked within the sign-in limit, so
  the form is no way round it. Every session of the account ends with the
  change, this one too (WeKan's passwordChangeRequired.js), and so does
  WeKan's setPassword, a site admin's. In a shared store the HTML5 view
  signs in with a Meteor login token in services.resume, as WeKan does, so
  WeKan and WeLite see the same sessions. 273 of WeKan's tests pass.
- Add Member Settings' Change Language to the HTML5 view (WeKan's
  changeLanguagePopup): every language by its name, with its language's
  flag, its region's flag and name and (RTL), across the whole window. The
  flags come from WeKan's languageFlags.js (`releases/genflags.py` makes
  `src/wlflags.inc`, `src/wlflag.pas` draws them), and `tests/langflag.py`
  compares them with WeKan's own for each of its languages.
- Bring the catalogs up to WeKan's (`releases/synclang.py`): each text a
  catalog has is now WeKan's, so the corrections made in WeKan - a Veps or
  Tamazight catalog that held Finnish or Arabic, a Mongolian one that held
  Russian - reach WeLite. `tests/catalogs.py` fails on a text that differs
  from WeKan's or a placeholder that is not the English one. 277 of WeKan's
  tests pass.
- Add the Filter sidebar's Advanced Filter to the HTML5 view (WeKan's
  advancedFilter.js, as Weddy's advanced_filter.go): custom fields by name,
  a dropdown by its option's name, numbers by the whole token, date fields
  and the card's own @dates by range, `= none`, regexes, and/or, not and
  brackets. One that does not parse keeps the last that did (?last=). SQLite
  has no regular expressions to give, so `src/wladvf.pas` evaluates the
  filter in Pascal, card by card - nothing typed reaches the database as
  SQL. `tests/advfilter.py` checks it as data. 279 of WeKan's tests pass.
- Show an SVG attachment as an image again (WeKan's svgSanitizer.js and
  svgResponse.js, as Weddy's svg_sanitize.go): stored sanitized and served
  sanitized again, inline, under `default-src 'none'; ... sandbox` - no
  script, foreignObject, animation or frame element, no on* handler, no
  script URL however it is spelled, no data: document, no dangerous style,
  no DOCTYPE or entity. `src/wlsvg.pas` reads the XML itself, so no entity
  is ever expanded; a file that is not well-formed is only downloaded.
  Active content taken out is recorded in Admin Panel / Problems
  (FileBleed). An SVG is a card's cover and the board's background too.
  `tests/svgclean.py` checks the sanitizer as data.
- Fix the attachment route of a shared store: its query aliased the
  attachments table beside LiveAttachmentSQL, which names it, so every
  attachment answered 404; the guard in `tests/view.py` now also finds
  the JOIN form. 280 of WeKan's tests pass.
- With no language chosen, show the HTML5 view in the browser's own
  languages, as WeKan's preferredLanguage does: welite.js gives the server
  navigator.languages in the `welite-languages` cookie and draws the page
  again once, and the server takes the first WeKan has, with WeKan's
  aliases (vep is ve-PP, es-419 es-LA...), which Accept-Language now uses
  too. Nothing is saved in the profile, and a chosen language wins. The
  page is drawn again only when that gives another language than the
  page's: welite.js chooses among the view's tags as WeKan's
  matchBrowserLanguage does.
- Add WeKan's mobile view of the board (swimlanes.jade, isMiniScreen): in
  mobile mode every list of a swimlane is a compact row (miniList), and
  the one chosen opens inside its own swimlane while the other swimlanes
  keep their rows. weddy.js decides the mode as before; welite.js tells the
  server in the `welite-mobile` cookie and the chosen list (WeKan's Session
  currentList) in `welite-list`, and draws the board again only when the
  mode differs from what was drawn. 286 of WeKan's tests pass.
- Add WeKan's Rules (`src/wlrules.pas`): the board's Rules page
  (/b/:id/:slug/rules) with its list, the wizard - title, trigger, action -
  and the Workflow view's palette; the rules.createRule, updateRule,
  deleteRule and setEnabled methods, a board admin's, with RuleBleed's check
  that an action names only a board its creator may change (a refusal is in
  Admin Panel / Problems); and the engine. A request that writes runs the
  rules its activities start before it answers: card created, moved (to a
  list, or forward or back), archived, restored, commented, labels, members,
  assignees, checklists, items, attachments, dates, and a title or
  description containing a text; the actions move to the top or bottom,
  archive, restore, color, labels, members, assignees, checklists and their
  items, swimlane, comment, complete and dates, with WeKan's {variables}.
  Rules started by rules stop 5 deep (BypassBleed's rule loop, recorded).
  The page is Weddy's rules.pug: `releases/pugtpl` turns a Pug template into
  the Go template text Weddy draws, and `src/wltpl.pas` draws that text, so
  Weddy's other pages can come the same way. `src/wlcase.pas` gives upper and
  lower case without a unicodestring manager, which WeLite has none of.
  `tests/tpl.py` and `tests/textcase.py` check both as data. 368 of WeKan's
  tests pass.
- Add the rest of WeKan's Rules that the Rules page offers: button rules -
  the board's in its header, the card's on the opened card - and
  rules.runButton (RuleButtonBleed: a button outside the writable board is
  refused and recorded); the Copy Card action, which copies a card once per
  event and never into a list or a board its user may not change; the
  advanced-filter trigger, which reads the card as it is on every card
  activity; the Wrike workflow import and the rules' JSON, CSV and Wrike
  downloads (`src/wlwrike.pas`, `tests/wrike.py`); and Board Settings' Rules
  entries on the board. rules.updateRule changes a rule's trigger and action
  where they are, as WeKan does, and copies one another rule shares.
- Write WeKan's activities where they were missing: createCard for every new
  card, a-changedTitle and a-changedDescription when a card's text changes,
  setCustomField and unsetCustomField when a custom field's value does - what
  the card's activities show and what the rules start from. Add WeKan's
  /cards/update (a card's title and description), createCardWithDueDate
  (AuthBleed recorded) and setCardCustomFieldCheckbox, -Currency and
  -Assigned methods. A copied card's ObjectId-keyed rows (written by a
  database tool) are copied too. 393 of WeKan's tests pass.
- Add the Rules' history, as WeKan's server/lib/ruleHistory.js: every
  rule write - from the Rules page or the REST API - is one changeHistory
  row with the rule's snapshot before and after, in the board's hash chain
  (`src/wlchhist.pas`; `src/wlchhash.pas` writes WeKan's canonical text,
  numbers and arrays included, `tests/histhash.py`).
  changeHistory.undoLast and redoLast put it back for a board admin and
  refuse to overwrite another admin's newer edit; restore takes an older
  snapshot on purpose, never replacing a part another rule shares. A REST
  edit keeps the rule's button fields in step with its trigger.
- Draw the board again when it changes elsewhere, as Weddy's live board:
  weddy.js' EventSource reads /b/:id/live, which says board-changed when the
  board's cards, lists, swimlanes, activities or rules change - naming the
  page that changed it, which keeps what it drew (a rule's change is drawn
  on every page, its own too, as its buttons are the server's). 402 of
  WeKan's tests pass.
- Add the Sort List, Link Card and Create Card rule actions: a list's cards in the order
  of their name, creation, change or due date; a linked card in a list of a
  board the rule's user may change, and nothing - recorded as RuleBleed - in
  one they may not; a follow-up card named with {variables}. `tests/rules.py`
  runs the rules on FerretDB over HTTP:
  both actions, their refusal, and the history's undo, redo, conflict and
  refusal. 406 of WeKan's tests pass.
- Refuse every way to write an admin-only custom field (#3141,
  AdminFieldBleed, recorded in Admin Panel / Problems with the account's
  name): Meteor's /cards/update takes only $set customFields.N.value of a
  field the user may write, and a replace, $push or $unset of the array, a
  /cards/insert or copyCard naming such a field, the REST card edit, and a
  non-admin's /customFields/insert or update of adminOnly are refused. WeKan's
  copyCard copies a card without the values its copier may not write. 415 of
  WeKan's tests pass.
- Add Admin Panel / Problems / Security Report (`src/wlprob.pas`, Weddy's
  securityreport.pug): the security stream's summary rows - kind, source,
  the most recent account and how many times - newest first, searched and a
  page at a time, for a site admin. 416 of WeKan's tests pass.
- Add Admin Panel / Problems / Password length (WeKan's
  passwordLengthReport, Weddy's passwordlength.pug): the minimum and its
  enforcement, saved as the Admin Panel's login settings, and the report of
  who signs in with a shorter password - one row an account, counted, with
  its address and both sign-in times, by Too short, Fixed and All. While the
  minimum is enforced, such an account changes its password before anything
  else (WeKan's passwordChangeRequired), and the change fixes its row. The
  sign-up form keeps WeKan's own minimum of 6 while none is enforced. 421 of
  WeKan's tests pass.
- Draw a member's uploaded avatar in the board's members widget at the path
  WeKan is served under now (WeKan's avatarDisplayUrl, `src/wlavatar.pas`):
  an old host or ROOT_URL prefix before `/cdn/storage/avatars/` is dropped,
  anything that is not a WeKan avatar is left as stored and escaped. Answer
  WeKan's isAvatarUploadBlocked (#4740) from Admin Panel's
  attachmentStorageSettings. `tests/avatar.py` compares every case with
  WeKan's own JavaScript. 424 of WeKan's tests pass.
- Draw every date in the format WeKan would (`src/wldatef.pas`, WeKan's
  resolveDateFormat): the member's own while their override is on, else the
  board's, else Admin Panel's, else YYYY-MM-DD, with or without the time.
  `tests/datefmt.py` compares all 512 combinations with WeKan's own
  JavaScript. Add Member Settings / Date (format, first day of the week,
  calendar) and Change Settings (#6835, its nine toggles), Board Settings /
  Date with the week of the year for a board admin of the board's own, and
  Admin Panel / Settings / Appearance's date format for everyone and Hide
  Logo, with WeKan's changeDateFormat, changeStartDayOfWeek,
  changeCalendarSystem, setBoardDateFormat, the toggles and /settings/update
  - each refusing a format that is not one of WeKan's six, and the last
  anybody but the site admin and any other field. A change of the board's or
  Admin Panel's format draws the board's other pages again, a guest's page of
  a public board too, which now opens in the HTML5 view.
- Draw the opened card's sections in the board's Card Settings order (WeKan's
  one section model), each section this card has something for, Date and
  Card under their own headings. 427 of WeKan's tests pass.
- Add Board Settings / Card (WeKan's boardCardSettingsPopup, `src/wlcardst.pas`
  from Weddy's table of WeKan's rows): the Minicard and Card panes side by
  side, each section's checkbox and rows, the section and row drags, the
  folds, the splitter, the hamburgers (Ask for move reason, Subtasks
  Settings) and the custom fields edited and created in place. The card and
  the minicard follow their pane: its sections, its rows (the card's dates,
  the minicard's dates, people and comments), none of a hidden section.
  /boards/update writes exactly Card Settings' own fields for an admin of the
  board's own (others refused and recorded, AuthBleed), /users/update also
  the user's own split and labels text, and setCollapsedCardSection,
  setShowLabelTextOverride and /customFields/update are added. 11 of WeKan's
  Card Settings tests pass; 437 of WeKan's tests pass in one run.
- Draw the rows' new minicard and card sides as Card Settings has them:
  Requested By, location, last activity, the description's badge and the
  card colour on the minicard; the caret folding the card's details (WeKan's
  setCardCollapsed, the user's own), the swimlane name, the header's colour
  and the description's badge on the card. A colour is a class only when it
  is a colour name. A board's settings written by another server or a
  database tool draw its open pages again. The board page reads the
  minicards' sides with its cards and the profile once, so it is no slower
  for them. 13 of WeKan's 14 Card Settings tests pass, and 440 of WeKan's
  tests in one run.
- Add Card's hamburger's table of what may be dragged on the board (WeKan's
  setBoardDragging, a board admin's or the site admin's) and Subtasks
  Settings' deposit board and list: only a board the user may write, and a
  list or swimlane on it; anything else is refused and recorded
  (SubtaskDepositBleed).
- Run WeKan's scheduled rule triggers (`src/wlsched.pas`, WeKan's
  scheduledRules.js, cronSchedule.js and scheduledDueFilter.js): a cron
  schedule in UTC, a calendar one (once, daily, weekdays, weekly, monthly) at
  its time of day, and a card's due or start date or its days in its list -
  each once in its minute, as the board's first admin, its actions on the
  cards it chooses and then the rules those start. The maintenance pass runs
  them at the start of each minute and catches up on missed ones.
  `tests/sched.py` compares 286 answers with WeKan's own JavaScript;
  `tests/rules.py` runs one end to end, and a disabled and an invalid one.
- Keep a card's title and description in History (WeKan's
  changeHistoryGroups diffFields: added, edited, removed) from the card
  details, `/cards/update` and the REST API, and undo and redo them - never
  over a newer edit (history-conflict). A title may be cleared and is kept
  without the spaces around it, as WeKan keeps it. Add lists.softRemove, and
  undo and redo of a deleted list with the cards of its batch only (#1023); a
  soft delete and its undo draw the board's pages again.
- Add Member Settings / Change Avatar (WeKan's changeAvatarPopup): upload one
  PNG, JPEG, GIF or WebP picture of at most 72 KB, judged by its content, unless
  Admin Panel blocks avatar uploads; choose between the uploaded ones and the
  initials, and delete one. `/cdn/storage/avatars/:id` serves it to a
  signed-in user, and to anybody only while its owner is on a public board,
  as a picture only (nosniff, sandboxed). An anonymous download of any other
  avatar is refused and recorded (PortraitBleed), as is an anonymous request
  for one that is not there (RelicAvatarBleed); a page or an SVG named a PNG,
  a file too large, and a choice or delete of somebody else's avatar are
  refused. `tests/view.py` checks each.
- Add WeKan's WIP limit methods, a board admin's: applyWipLimit (1 for a
  value below one, NaN or infinite), enableWipLimit and enableSoftLimit.
  Restore a card from the Archive into its own list only while a hard limit
  has not filled it - every open card of the list counts, in every swimlane
  (#2095) - else let the user choose a list with room (#6772, WeKan's
  restoreArchivedCardToListPopup); Restore all leaves the rest in the
  Archive and says how many. A soft limit only warns. `tests/view.py` checks
  the methods' refusals and each restore, and WeKan's restore-wip-limit spec
  passes.
- Add WeKan's changeHistory.page, the read every History view makes: a
  board's, swimlane's, list's or card's rows and what is in them, a user's or
  an entity's, newest first, searched (the change, its kind and the text of
  both contents), paged - past the end, the last page - with each author's
  count. Only the rows the caller may read are in it, and counted: on a
  board they can see, and for an assigned-only member about a card assigned
  to them; a board they cannot see answers not-authorized, a row holding card
  custom fields is a board or site admin's only. Restore a card's title or
  description row as WeKan does, for whoever may edit that card where it is
  now - an assigned-only writer their own card - and record the restore.
  A card's own History rows now carry its card, list and swimlane, as
  WeKan's do, so the card's, list's and swimlane's History find them.
  `tests/rules.py` checks the page and the restore, and five of WeKan's
  history-read-scope tests pass.
- Give WeKan's attachment API an assigned-only member's rules (AssignedBleed's
  read siblings, UnassignedAttachBleed): `/api/attachment/list` lets them in
  and lists only their own cards' files; info and download refuse another
  card's (403, recorded as AssignedBleed); upload, the REST delete and the
  new api.attachment.delete method change only their own card's
  (UnassignedAttachBleed otherwise) - an assigned-only writer may, on that
  card, as in WeKan. A raw upload takes any body but JSON, as WeKan's does.
  `tests/view.py` checks each allowed and refused call; WeKan's
  assigned-only-reads list test and unassigned-attach-bleed pass.
- Draw the board for an assigned-only member (WeKan's isVisibleBy and
  assignedOnlyCardScope): of its cards only those assigned to them, on the
  board, opened by address and in the Archive; the board's activities are not
  theirs. `tests/view.py` checks each, and all six of WeKan's
  history-read-scope tests pass.
- Read an API token from WeKan's authToken query parameter too, as WeKan's
  export links carry it; an assigned-only member's unfiltered board export is
  refused with 403, as WeKan's export-access tests.
- Add WeKan's board announcement (#1566): a board admin's text, from the
  board menu, shown to every member above the board as plain text until they
  dismiss it, and again after it is edited; in a shared store it is the board
  document's own, its version a date WeKan reads. A member's own dismissal no
  longer keeps the next change from reaching their page. Board settings an
  assigned-only member keeps of their own (their dismissal among them) are
  theirs to write. `tests/view.py` checks each; WeKan's board-announcement
  passes, its four languages too.
- In the HTML5 mobile view, Back returns from an open list to its
  swimlane's compact list rows. WeKan's mobile swimlane spec passes in WeLite
  and Weddy.
- Verify Argon2d, Argon2i and Argon2id v16/v19 against the official C
  reference at tag `20190702` (`62358ba2123abd17fccf2a108a301d4b52c01a7c`).
  The standard and checked builds pass, including legacy PHC records,
  secret and associated data, and varied lane and pass counts.
- Verify the directory-free embedded server with the current cookieless
  sign-in and form navigation on both SQLite backends. The HTTP test
  checks translated pages, private SQL resources and clean shutdown.
- Verify path decoding across every declared route key, including keys
  used outside the main API unit. The regular and checked builds pass.
- Run the short-path provisioning and offline migration tests in native
  storage mode. Both SQLite backends verify persistent tenant paths and
  reopening the migrated data.
- Pass the full live FerretDB interoperability test on linked and CLI
  SQLite with the regenerated model. It checks bidirectional BSON writes,
  child projections, rollback and reopening existing stores.
- Regenerate the shared SQLite model from the current schema. Preserve
  list collapse as a BSON boolean and make the model freshness check pass.
- Update the native keypad test to check the three-row control and its
  explicit left-to-right direction. The test passes on both SQLite backends.
- Show ISO week numbers next to the dates on cards and minicards in the
  HTML5 view. The member can switch them on or off from the board Date
  menu, and the open board updates immediately.
- Match existing bracket labels with Unicode case folding, including
  accented letters, Greek and multi-character folds such as ß and SS.
  The comparison works in linked SQLite and the SQLite CLI.
- Apply the optional bracket label from a new card title within the card
  composer transaction. Board admins can create a missing label with the
  first unused palette color. The shared #6810 browser scenario passes.
- Add one card per nonempty title line when separate cards are selected.
  The batch uses one SQLite transaction and preserves title order at the
  top or bottom of the list. The shared #6827 browser scenario passes.
- Respect Keep the Add card form open in the HTML5 view. The composer
  closes by default. With the preference on, a successful save opens an
  empty, focused composer in the same list and position.
- Apply Member Settings' Show focus outline choice in the HTML5 view.
  The focus ring is on by default, and a saved choice to hide it takes
  effect immediately and after reload.
- Add WeKan's Create Board to the header (header.jade's createBoardForm):
  one private board with a Default swimlane, or one a line when the title
  has many lines and "Add many lines as separate items" is chosen, for a user
  the Admin Panel's board creation policy lets create one. Put Member
  Settings' Submit editors with Enter on the page's body
  (data-submit-on-enter), so every editor follows it, and add the board
  header's board view switcher, with Swimlanes, the one view WeLite draws.
  `tests/view.py` passed with linked and CLI SQLite, covering board creation,
  the body setting and the view switcher. All 21 listed
  editor-enter-preference scenarios passed in Chromium.
- Keep what was done in a custom field's editor opened before the last save
  is drawn: a box turned over is turned over from the new value, a changed
  text is kept (Weddy's weddy.js, as its fix of 03-cards-operations' checkbox
  test).
- Follow Admin Panel / Settings / Features / Turn off all webhooks
  (webhooksDisabled, as WeKan and Weddy set it in the shared store): while it
  is on, a board admin adds and changes no webhook - REST or the HTML4 view's
  Outgoing Webhooks - each attempt recorded in Problems; a delete still
  works. WeLite sends no webhooks itself. `tests/rules.py` checks each.
- Serve a file at WeKan's older address too, /cfs/files/attachments/:id,
  and to an API client's Bearer token; an assigned-only member gets their own
  cards' files and a 403 for another card's, recorded as AssignedBleed. Add
  WeKan's searchAttachmentDocumentText: the board's documents whose extracted
  text has the words, of an assigned-only member's own cards only
  (GHSA-3cgr-47wm-9cc9). `tests/view.py` checks each; both of WeKan's
  assigned-only-reads tests pass.
- Add WeKan's createBoardFromCard: a card becomes a link to a new board of
  the caller's, as private as the policy wants, by a writer of its board or
  an assigned-only writer on their own card; archiveSelectedCards lets that
  writer archive their own cards and answers how many. A card not theirs is
  refused and recorded as UnassignedArchiveBleed (GHSA-6xqf-jh8x-4wxc).
  `tests/view.py` checks each; WeKan's assigned-card-methods passes.
- Add Board Settings / Swimlane / One shared list header row (#6902,
  sharedListHeaders): every swimlane shows every list of the board, each with
  the cards of the swimlane it is shown in, under the first swimlane's
  headers, and the swimlanes scroll sideways together; nothing is written to
  a list. Without it each swimlane shows its own lists as before.
- Draw a board again when it changed between its page and its live
  connection: the page names the board as it drew it, and the connection
  sends the change at once. A REST write right after the page loaded was
  never shown (rules-history's REST button test, now and then).
- Give WeKan's scripts and tests Blaze.getData(element): a list's or card's
  id, from the element, and nothing else.
- Run 87 more of WeKan's own tests that Weddy passes, in
  `tests/wkui/specs.txt`: the REST API, viewport, RTL, stability,
  notification and board-action specs among them, and shared-list-row-6902.
- End the live board's stream as soon as its page closes it, rather than at
  the next ping up to 15 seconds later, so a stopping server no longer waits
  for it.
- A copy of a card whose source `_id` is an ObjectId gets a string id, and
  only an ObjectId: a source `_id` of any other type is refused again as no
  identity. `/b/:id/:slug/rules` is the board's Rules page now.
- Bring the 189 catalogs that lacked them up to en.jsn's keys and order from
  WeKan's catalogs (`releases/synclang.py` now adds a missing key); the
  enrollment texts of 2026-11-18 had reached only a few of them. Bosnian
  "Bajtovi" in place of the English "Bytes", in WeKan first.
- Bring `tests/admin.py` and the suites it runs, and the sign-in, enrollment,
  session, OTP and copy suites, up to the signed-in page that sign-in and
  registration answer with since fd5f992 (2026-11-19): the session is read
  from its forms, navigation from its POSTed buttons, and a move from the
  board redraws it in place. A navigation button's caption is now escaped as
  element content, not only as an attribute.
- Verify on linked and CLI SQLite (`tests/view.py`): the choice by
  User-Agent, the toggle URL, every page over HTTP, the cookie sign-in and
  Log Out, the switch both ways, and negative cases - a user who is no member,
  a forged cookie, another browser presenting the session, retro browsers.

## 2026-11-26 WeKan's URL routes

- Serve a board at WeKan's `/b/:id/:slug` and a card at
  `/b/:boardId/:slug/:cardId` (WeKan's config/router.js), and registration at
  `/sign-up`. The slug is not checked, as in WeKan, and `/b/:id` is the board
  too. WeKan's own `/b/templates` and `/b/:id/:slug/rules` are not boards.
- Build every board, card and registration link with these routes and the
  board's stored slug (`src/wlroutes.pas`). The former `/board?id=`,
  `/board/card?id=&card=` and `/register` still open the same pages, so old
  links keep working. A Designer page cannot take a WeKan route.
- A board its viewer may change still opens a card inside its POSTed form, so
  the session never goes into a URL.
- Verify on linked and CLI SQLite (`tests/routes.py`): the builders and the
  parser, every route over HTTP, links in All Boards and on the board, the
  former routes, and negative cases - an unknown board, a path with more
  parts, `/b/templates`, and no board without a session.

## 2026-11-22 Read WeKan data folders as HTML4 kanban

- Read WeKan's own folders read-only, in FreePascal: FerretDB v1 SQLite
  databases in `files/db`, through `_ferretdb_collections` and TEXT or JSONB
  `_ferretdb_sjson` documents, and Meteor-Files attachments in
  `files/attachments`. Find Docker and bundle `WRITABLE_PATH` folders, Snap
  `files` folders and Weddy `domains/<domain>` folders with their Cloud Panel
  dates under the roots in `WELITE_WEKAN_ROOTS`.
- Open a running FerretDB's WAL database with `mode=ro` and a stopped one with
  `immutable=1`, so no file is created or changed; refuse hot journals and
  short-name sidecars. Serve an attachment only as a single checked file name
  inside the attachments folder, never a path from the database or the URL.
- Show the domains with card, attachment and database sizes, the boards of a
  domain, a board as swimlanes by lists with labels, members, dates and
  counts, a card with its description, custom fields, checklists, comments
  and attachments, and an attachment viewer and download. Only the Global
  Admin sees these pages, because WeKan's accounts are not WeLite's.
- Add WeKan's `wekan-data-no-database` message in every language and reuse
  WeKan's database and Cloud Panel date captions.
- Verify on linked and CLI SQLite against databases written by FerretDB
  v1.110.0, live and stopped, including path traversal, symbolic links,
  malformed databases, HTML escaping and an unchanged data folder.

## 2026-11-19 Combine board movement arrows

- Use one set of arrows to navigate the viewport when nothing is selected
  and to move checked cards, lists or swimlanes. Add edge arrows in all
  four directions and keep the viewport in place for selected-item moves.

## 2026-11-19 Edit accounts in Admin Panel / People

- Add local accounts, rename them, replace passwords, manage TOTP and confirm
  account deletion through server-rendered forms. Bind each edit to its
  account and operation, hide stored credentials, and revoke affected sessions
  when identity or credentials change. Verify the forms with JavaScript and
  first-party cookies disabled.

## 2026-11-19 Group the minimap by viewport size

- Use the selected list and swimlane counts as the minimap tile size and
  show any remaining lists or lanes in smaller edge tiles.
- Number duplicate sample list and card captions and descriptions. Update
  existing demo data once, retaining manually edited text.

## 2026-11-19 Add a configurable Kanban viewport

- Put wrapping POST navigation under the board title, followed by viewport
  arrows, coordinates, size selectors and the minimap. Put the selection
  keypad, actions and summary before the first visible swimlane.
- Show six lists by four swimlanes by default. Let both sizes range from 1
  through 40 and retain them during viewport navigation. Replace board-view
  links with buttons.
- Expand the garden example to eight lanes, 80 lists and 248 cards. Add the
  sample rows to existing example databases once, preserving earlier edits.

## 2026-11-19 Add a local Kanban example and board calendar

- Create an isolated SQLite example from the build menu with three accounts,
  a colored board, lanes, lists, cards, labels, and assignments. Run the
  example on loopback and keep any existing example edits when selecting it again.
- Show board card due dates in an HTML4 month grid. Month navigation and card
  buttons carry the language and session in POST fields. Verify the example in
  Chromium with JavaScript and first-party cookies disabled.

## 2026-11-19 Reuse WeKan's account-created message

- Use WeKan's `account-created` message when registration saves the account
  and session creation fails. Synchronize the message from the WeKan catalogs
  and remove the redundant WeLite key.
- Verify the Finnish failure message, persisted account, and subsequent
  sign-in on linked and CLI SQLite. Run required-factor setup, confirmation
  and sign-in in Chromium with JavaScript and first-party cookies disabled
  on both backends.

## 2026-11-19 Fill Azerbaijani enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Azerbaijani form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Armenian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Armenian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Georgian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Georgian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Macedonian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Macedonian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Serbian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Serbian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Albanian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Albanian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Maltese enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Maltese form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Scottish Gaelic enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the setup form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Irish enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Irish form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Welsh enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Welsh form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-19 Fill Malay enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Malay form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Swahili enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Swahili form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Afrikaans enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Afrikaans form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Esperanto enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Esperanto form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Lithuanian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Lithuanian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Latvian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Latvian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Galician enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Galician form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Basque enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Basque form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Catalan enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Catalan form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Slovenian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Slovenian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Croatian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Croatian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Bulgarian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Bulgarian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Icelandic enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Icelandic form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Norwegian Bokmål enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Bokmål form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Tamil enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Tamil form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Bengali enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Bengali form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Hindi enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Hindi form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Thai enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Thai form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Persian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the right-to-left Persian form over HTTP and in Chromium with
  JavaScript and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Hebrew enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the right-to-left Hebrew form over HTTP and in Chromium with
  JavaScript and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Russian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Russian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Korean enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Korean form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Japanese enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Japanese form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Ukrainian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Ukrainian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Vietnamese enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Vietnamese form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Indonesian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Indonesian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Turkish enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Turkish form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Greek enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Greek form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Portuguese enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Portuguese form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Danish enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Danish form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Romanian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Romanian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Hungarian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Hungarian form over HTTP and in Chromium with JavaScript
  and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Slovak enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Slovak form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Czech enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Czech form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Polish enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Polish form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Dutch enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Dutch form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Swedish enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Swedish form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Italian enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Italian form over HTTP and in Chromium with JavaScript and
  first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill Spanish enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the Spanish enrollment form over HTTP and in Chromium with
  JavaScript and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Fill French enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify French and Canadian French parent fallback on both SQLite
  backends, including Chromium with JavaScript and first-party cookies
  disabled.

## 2026-11-18 Fill German enrollment and registration messages

- Translate twelve setup, registration and authentication messages.
  Verify the German enrollment form over HTTP and in Chromium with
  JavaScript and first-party cookies disabled on both SQLite backends.

## 2026-11-18 Localize disabled password registration

- Translate the shared-store password registration denial in Finnish
  and Arabic. Both SQLite backends verify the Arabic response when
  FerretDB policy disables password registration, with no account or
  session created.

## 2026-11-18 Localize registration recovery after a session write failure

- Tell users in Finnish and Arabic that their account was saved and they
  can sign in. Linked and CLI tests verify the Finnish response, absence
  of a new session token and successful sign-in after storage recovers.

## 2026-11-18 Localize sign-in session creation failures

- Translate the session creation error in Finnish and Arabic. Verify that
  a forced token write failure returns the Arabic 500 response without
  a redirect or a new token on both SQLite backends.

## 2026-11-18 Localize the Global Admin registration denial

- Translate the public registration denial in Finnish and Arabic.
  Linked and CLI tenant tests verify the Arabic 403 response and
  the absence of a session redirect.

## 2026-11-18 Localize the enrollment storage error

- Translate the setup failure message in Finnish and Arabic. Verify the
  Finnish response during a forced storage failure, including rollback,
  HTTP status and privacy headers, on both SQLite backends.

## 2026-11-18 Localize authentication rate-limit messages

- Show the retry message in Finnish and Arabic for sign-in and enrollment.
  Linked and CLI HTTP tests verify the 429 status, Retry-After and enrollment
  privacy headers. Chromium also verifies enrollment with JavaScript and
  first-party cookies disabled on both backends.

## 2026-11-18 Localize the first-account administrator notice

- Translate the registration notice in Finnish and Arabic. Verify it
  appears before the first account and disappears after registration
  on both SQLite backends.

## 2026-11-18 Localize the required enrollment registration confirmation

- Use the locale catalog for the account-created heading and page title
  when two-factor setup is still required. Verify Finnish Chromium and
  Arabic HTTP rendering on both SQLite backends, with the existing
  session-free setup handoff.

## 2026-11-18 Pass the expanded WeKan REST suite on both SQLite backends

- Pass all 117 cases across 23 specs with linked SQLite (2.2 minutes)
  and the SQLite CLI. Verify the same frozen WeLite `017c9ce` and WeKan
  `d2966d0624` sources on both backends using FerretDB `c33d4a9a`
  with external collection discovery.
- Verify server-rendered REST browser workflows with JavaScript disabled
  and Cookie request headers removed. Separate native board and enrollment
  tests verify Chromium's first-party cookie blocking directly.

## 2026-11-18 Associate registration labels with their controls

- Link the localized username, password and confirmation labels to their
  HTML inputs. Verify Finnish registration and subsequent enrollment by
  label in Chromium with JavaScript and first-party cookies disabled
  on both SQLite backends.

## 2026-11-18 Fill missing Arabic catalog entries

- Carry over 4,029 maintained Arabic strings for matching WeKan source
  entries in ar, ar-DZ, ar-EG and ary. Keep existing Arabic prose and
  protected tokens. Verify the catalog audit and the People, webhook
  settings and attachment specs on both SQLite backends.

## 2026-11-18 Verify enrollment with browser-level cookie blocking

- Run board and enrollment workflows with an isolated Chromium profile
  that blocks first-party cookies and disables JavaScript. A loopback
  probe verifies both settings before each workflow.

## 2026-11-18 Correct Arabic sign-in and registration captions

- Replace seven English or French authentication strings in each of four
  Arabic catalogs with the maintained WeKan translations. Verify localized
  registration validation, account links and code labels over HTTP with
  both SQLite backends.

## 2026-11-18 Fall back to the parent catalog for missing regional strings

- Prefer the installed regional catalog, then its installed parent for
  missing or empty values, then English. Preserve the selected language
  and direction. Verify Arabic Algeria and Egypt over HTTP and Chromium
  on both SQLite backends.
- Catalog conversion publishes matching browser and strict-JSON catalogs
  for 245 installed identities with names, direction and portable assets.
  Negotiation validates disk and embedded catalogs and handles explicit,
  profile and weighted-header precedence with aliases and parent fallback.

## 2026-11-18 Localize authentication error page titles

- Render the sign-in, two-factor setup and registration error page titles
  from the viewer's catalog. Verify Finnish and Arabic titles with the
  existing admission status, privacy headers and direction.

## 2026-11-18 Translate the remaining two-factor setup instructions

- Use the catalog for setup denial, time-based code parameters and the next
  sign-in instructions. Verify the Finnish setup and confirmation workflow and
  the Arabic denial in Chromium with JavaScript disabled and no Cookie headers
  on both SQLite backends. Other locales use the English fallback.

## 2026-11-18 Keep untitled cards visible and reachable

- Use the localized Card caption for blank titles on boards, card detail
  pages and subtask links. Keep the stored title unchanged and verify the
  board link opens the card in Chromium with JavaScript disabled and no cookies.

## 2026-11-18 Verify FerretDB account index boundaries

- Check real Mongo-wire account index creation and nested resume-token
  lookup against FerretDB. Document sparse metadata and nested multikey
  limitations in the interoperability notes.

## 2026-11-18 Verify the current Amiga-family disk builds

- Cross-link SQLite CLI builds for m68k AmigaOS, PowerPC AmigaOS 4 and
  PowerPC MorphOS. Recheck the missing socket-library startup diagnostic
  under vamos with the newly built m68k binary.

## 2026-11-18 Match WeKan REST card title updates

- Clear card titles with an explicit empty string in JSON and form PUT requests.
  Reject invalid title types before writing other fields, preserve omitted titles
  and return 404 for archived cards. Verify persistence and board rendering on
  both SQLite backends with the upstream card-title spec.

## 2026-11-18 Localize the two-factor setup password instructions

- Render the password setup instructions from the language catalog. Verify Finnish
  and Arabic on both SQLite backends over HTTP and in Chromium with JavaScript
  disabled and Cookie request headers removed. Other locales use the English fallback.

## 2026-11-18 Diagnose a missing Amiga TCP/IP stack

- Stop HTTP startup before socket calls when bsdsocket.library is unavailable.
  Verify the diagnostic and exit status with the m68k build under vamos.
  The offline initadmin command bypasses the socket requirement.

## 2026-11-18 Check the Amiga Free Pascal thread driver

- Verify that the linked scratch server can load `athreads` and reach
  native process creation with its maintenance worker enabled.

## 2026-11-18 Trace synchronous Amiga startup to the socket library

- Run a scratch linked server without worker threads and trace its next
  startup failure to the Amiga socket library call under vamos.

## 2026-11-18 Initialize the Amiga registry with linked SQLite

- Cross-link the full disk server in a scratch build and verify its
  global registry on Linux. Identify missing thread support at startup.

## 2026-11-18 Load the WeLite tenant schema with linked Amiga SQLite

- Execute the full tenant schema in a fresh database using the linked
  Pascal probe. Verify database integrity under vamos and on Linux.

## 2026-11-18 Write an Amiga SQLite database from linked Pascal

- Identify the default VFS lock error and verify a persistent JSONB write
  using SQLite's dotfile VFS under 68040 emulation. Reopen the file on Linux
  and verify its integrity and value.

## 2026-11-18 Execute linked Amiga SQLite in-memory SQL

- Open and close an in-memory SQLite database and return JSON through a
  Pascal callback under 68040 emulation. Trace the remaining file I/O failure.

## 2026-11-18 Run a vlink-linked Amiga SQLite version probe

- Strip GCC archive debug relocations and select library members through
  vlink. Verify SQLite 3.53.4 through the Pascal C interface under vamos.
  Record the outstanding database open failure.

## 2026-11-18 Identify the Amiga SQLite process requirements

- Compare the pinned Amiga Free Pascal process implementation with the
  one-shot CLI and read snapshot protocols. Record the missing streams
  and the required runtime behavior.

## 2026-11-18 Trace packaged Amiga startup to the SQLite child call

- Verify that the packaged executable opens its resources and writes
  registry SQL scripts. Record the emulator's missing Execute support.

## 2026-11-18 Verify the packaged Amiga resource lookup

- Observe the packaged m68k server opening its renamed resource under
  vamos. Verify exact schema bytes and missing-sidecar failure with a
  resource probe under the same basename.

## 2026-11-18 Package the Amiga external resource file

- Collect the resource bundle under the same basename as the executable.
  Verify the embedded pair and stale resource cleanup on a disk rebuild.

## 2026-11-18 Localize Designer missing-page responses

- Use the viewer catalog for missing pages in Designer edit, export and
  save routes. Verify Arabic profile and Finnish query selection on 404s.

## 2026-11-18 Localize Designer widget sorting controls

- Use the viewer's Sort caption and ASCII direction markers. Keep
  widget sort commands independent of the displayed text.

## 2026-11-18 Verify standalone SQLite build and startup instructions

- Build both native variants and launch each against a fresh standalone
  database. Verify the Finnish home response and the native database path.

## 2026-11-18 Verify Free Pascal AROS target availability

- Confirm x86 and AMD64 accept the AROS target and identify 32-bit ARM
  support in the pinned compiler source. Record the compiler support
  still required for AROS ARM64, m68k and PowerPC.

## 2026-11-18 Cross-link the MorphOS PowerPC server

- Build disk and embedded CLI variants on ARM64 Linux. Verify the ELF
  architecture and exact public, locale and private SQL bytes in the
  embedded output. Reverify all Windows x86 and AMD64 build variants.

## 2026-11-18 Localize Designer import and export controls

- Translate the Designer import and export actions. Identify the JSON and
  ZIP upload controls by file format and label both file inputs.

## 2026-11-18 Reverify the upstream REST suite

- Pass all 114 cases across 22 specs from WeKan `7f7389a217` against
  WeLite `8a7dd5c` on both Linux SQLite backends in shared mode.
  The REST browser cases use JavaScript and cookies disabled.

## 2026-11-18 Label Designer widget fields

- Associate widget settings with their controls and use the viewer
  catalog for Type, Label, Name and Sort.

## 2026-11-18 Localize Designer widget actions

- Use the page viewer's catalog for widget Add, Edit, Save and Delete
  controls and the page editor Preview link.

## 2026-11-18 Localize Designer page settings

- Translate the page title label, access choices, edit heading and Save
  control. Associate settings labels with their fields and keep the
  submitted save command and access values independent of the captions.

## 2026-11-18 Localize the Designer page list

- Use the viewer catalog for page-list headings, status, row actions and the
  empty state. Verify the RTL listing and language-preserving forms over HTTP.

## 2026-11-18 Localize attachment form validation

- Show the viewer-language filename validation message for rejected renames
  and the confirmation prompt when a delete is submitted without confirmation.
  Verify the RTL error pages and attachment preservation in the HTTP suite.

## 2026-11-18 Cross-link the AmigaOS 4 PowerPC server

- Verify disk and embedded PowerPC CLI builds on ARM64 Linux and record
  the FPC linker-script adjustments. Verify public, locale and private
  SQL bytes in the embedded executable.

## 2026-11-18 Check GNU linking for the Amiga SQLite probe

- Produce a mixed FreePascal and GCC Hunk executable with Amiga GNU ld.
  Its startup fails under vamos, as does the smaller GNU-linked C control.
  The vlink control still executes successfully.

## 2026-11-18 Verify FreePascal and C linkage on Amiga m68k

- Link and call a GCC C object from FreePascal under vamos. Locate the
  remaining static SQLite link failure in the compiler runtime archive.

## 2026-11-18 Create the WeLite schema with the Amiga SQLite shell

- Run the real CLI startup options and load the schema under vamos with a
  512 KiB stack. Verify the resulting database passes the integrity check.
  WeLite writes query scripts, but vamos does not execute its SQLite child.

## 2026-11-18 Execute JSON queries in the Amiga SQLite shell

- Build SQLite 3.53.4 in single-threaded mode with the existing Amiga
  VFS patches. Verify JSON and JSONB queries in vamos and read back a
  database written by the shell. The startup script still fails in vamos.

## 2026-11-18 Build an Amiga SQLite 3.53.4 shell

- Run the Amiga C cross-compiler through QEMU on ARM64 Linux. Link the
  upstream shell with the Amiga SQLite library and verify the version
  under vamos. SQL execution still hits an emulator memory error.

## 2026-11-18 Probe the Amiga SQLite command-line port

- Execute the m68k SQLite 3.34 shell under vamos and verify an on-disk
  write and read. Its build lacks JSON support, and the startup script
  hits an emulator file-handle error. A compatible SQLite CLI is still open.

## 2026-11-18 Verify m68k resource loading under vamos

- Execute a FreePascal m68k probe and compare the schema bytes read from the
  full resource sidecar with the source file. The server reaches tenant
  registry initialization. SQLite CLI and complete HTTP runtime remain open.

## 2026-11-18 Link the Amiga m68k server

- Link both CLI SQLite server variants with vlink 0.18a. Verify AmigaOS
  executable headers and check representative asset, locale, and SQL bytes
  in the resource build’s companion file. Amiga runtime remains open.

## 2026-11-18 Build the Amiga m68k cross-toolchain on ARM64 Linux

- Build native ARM64 assembler and linker tools, then the FreePascal m68k
  cross-compiler and target packages. Link a stripped AmigaOS probe.
  WeLite server units compile. Full linking and runtime remain open.

## 2026-11-18 Verify signed-in attachment navigation in retro browsers

- Open the board’s Attachments link in Dillo and NetSurf and verify the
  Finnish response, authenticated board return link and cookie-free session.

## 2026-11-18 Verify signed-in board navigation in retro browsers

- Open the board URL emitted by the signed-in home page in Dillo and
  NetSurf. Verify the Finnish board and signed-in attachment link render
  without cookies.

## 2026-11-18 Verify cookie-free sign-in in retro browsers

- Submit the Finnish sign-in form in Dillo and NetSurf at 640×480. Verify
  the login redirect and signed-in home page preserve the Finnish locale
  without sending or issuing cookies.

## 2026-11-18 Verify Finnish form submission in retro browsers

- Check that Dillo and NetSurf submit the selected Finnish locale and
  receive the matching Content-Language header without cookies.

## 2026-11-18 Verify the sign-in language form in retro browsers

- At 640×480, submit the sign-in language form in Dillo and NetSurf and
  verify its successful HTTP request and response carry no cookies.

## 2026-11-18 Verify cookie-free retro browser navigation on the wire

- Confirm Dillo and NetSurf exchange no cookies on the HTML4 board load
  and viewport change at 640×480 and 320×480. Retain the minimap color
  and navigation checks.

## 2026-11-18 Correct Arabic labels in browser controls

- Restore the webhook name, value defaults, attachment preview and upload
  captions where Arabic catalogs contained Persian text. Chromium verifies
  the webhook label in all four Arabic locales without JavaScript or cookies.

## 2026-11-18 Correct regional Arabic People captions

- Restore the Algerian, Egyptian, and Moroccan Arabic short-name labels
  from their WeKan catalogs. Verify each locale on the organization and
  team tables with JavaScript and cookies disabled.

## 2026-11-18 Localize the People short-name column

- Use the existing catalog label for organization and team short names.
  Restore the Arabic label from WeKan. Chromium verifies the column and
  RTL layout with JavaScript and cookies disabled.

## 2026-11-18 Render webhook validation errors in HTML

- Return an HTML error and a link back to settings after invalid browser
  submissions. Preserve the session and page language. Verify invalid
  create and edit requests leave the stored webhooks unchanged.

## 2026-11-18 Localize browser webhook access errors

- Render HTML for signed-out requests, board access denials and rejected
  form tokens. Keep the status codes and REST error responses. Verify a
  Finnish sign-in link and Arabic RTL denial without cookies.

## 2026-11-18 Pass the full upstream REST suite on CLI SQLite

- Pass all 114 cases across 22 specs with the regular SQLite CLI. Chromium
  workflows run with JavaScript and cookies disabled. Linked SQLite also
  passes the complete suite.

## 2026-11-18 Run upstream CLI tests with the ordinary SQLite executable

- Load the test-only SQLite proxy only for runs that exercise injected
  snapshot writes. The upstream assignment and attachment browser cases
  pass through the regular SQLite CLI with JavaScript and cookies disabled.

## 2026-11-18 Record verified shared database workflows

- Record the Linux shared-database coverage for permissions, restart,
  rollback, clone and export, and short SQLite sidecars. The current
  linked run passes 114 upstream REST cases and 112 shared HTTP checks.

## 2026-11-18 Link attachment management from published boards

- Render the attachment link in the board shared by direct and published
  views. The signed-in link preserves the current language and session.
  Native HTTP checks verify Finnish navigation and signed-out refusal.

## 2026-11-18 Localize the attachment preview link

- Use the existing Preview translation for the raster preview action.
  Verify the Finnish label in Chromium with JavaScript and cookies disabled.
- Recheck HTML4 minimap navigation on Linux Dillo and NetSurf at both
  640×480 and 320×480.

## 2026-11-18 Verify the HTML attachment list in embedded builds

- Run copied linked and CLI executables without external asset or schema
  directories. Verify localized attachment-list errors and the signed-in
  Arabic RTL empty state, without JavaScript or cookies.

## 2026-11-18 Recheck Windows builds after the attachment and session changes

- Cross-compile Windows x86 and amd64 with disk and embedded assets on both
  SQLite backends. Check console executable headers and SQLite DLL imports.
  The Windows resolver probes compile. Windows runtime checks remain open.

## 2026-11-18 Run the upstream REST suite as one selection

- Select all 22 REST specs with `WELITE_WEKAN_API_SPECS=all`. Document the
  options for each SQLite backend and for filtering by test title. The
  complete linked SQLite run passed 114 cases.

## 2026-11-18 Verify both upstream browser board export modes

- Pass 41 upstream core REST cases on shared linked SQLite. On both shared
  SQLite backends, download board JSON from HTML with JavaScript and cookies
  disabled and verify that only the full export contains the attachment bytes.

## 2026-11-18 Pass the upstream webhook settings REST spec

- Pass all six cases on shared linked SQLite. The HTML settings page shows
  accepted REST updates and deletions after reload, retains rejected state
  and sibling webhooks, and works with JavaScript and cookies disabled.

## 2026-11-18 Revoke individual browser sessions through the REST API

- Allow site administrators to revoke a private browser session by its
  stored digest. The next authenticated request is rejected and other
  sessions remain active.
- Pass all four upstream revocation cases on linked and CLI SQLite with
  JavaScript and cookies disabled in the browser case.

## 2026-11-18 Pass upstream custom-field update and deletion specs

- Pass all seven REST cases on shared linked SQLite. Verify accepted names
  and scoped deletion on the HTML board with JavaScript and cookies disabled.
  The board retains sibling fields and their values.

## 2026-11-18 Verify the upstream Version Control Attachments workflow

- Open the board's HTML attachment list to preview raster images, download
  original bytes, rename files, and confirm removal. The Chromium spec passes
  with JavaScript and cookies disabled on both shared SQLite backends.
- Previews require a valid browser session and board read access. Other file
  types are served as downloads, and only writers see edit forms.

## 2026-11-18 Remove card attachments from HTML

- Require board write access, a card-scoped form token and confirmation.
  Reuse REST deletion semantics. Shared stores retain recovery bytes, while
  native stores remove the file. Verify both with linked SQLite.

## 2026-11-18 Rename card attachments from HTML

- Board writers can rename a card attachment from a form. Keep its extension,
  storage identifier, and bytes. Verify the rename and rejection of a missing
  form token with JavaScript and cookies disabled on linked and CLI SQLite.

## 2026-11-18 Pass the upstream card attachment cascade spec

- Verify single and bulk REST card deletion and HTML selection deletion on
  linked and CLI SQLite in Chromium with JavaScript and cookies disabled. Upload through the HTML
  form and check that deletion records history and activity, preserves bytes
  for recovery, and leaves sibling attachments intact.

## 2026-11-18 Pass the upstream dropdown deletion REST spec

- All three cases pass against WeLite and FerretDB with linked SQLite.
  Chromium verifies that a rejected deletion preserves both choices and a
  successful deletion removes only the requested option. The selected value
  remains intact after reload with JavaScript and cookies disabled.

## 2026-11-18 Pass the upstream card overtime REST spec

- Native Chromium shows the spent-time or overtime heading after JSON and
  form REST edits. Both upstream cases pass, including validation and scope.

## 2026-11-18 Pass the upstream subtask REST spec

- The original parent, validation and permission assertions pass. Native
  Chromium opens the parent card and shows the REST-created child after reload.

## 2026-11-18 Pass the upstream card archive and restore REST spec

- Native Chromium confirms archived cards disappear and restored cards
  return on reload. The original REST and Mongo authorization tests pass.

## 2026-11-18 Pass the upstream card-sort REST spec

- Both cases pass in native Chromium mode. Verify the persisted sort and
  the rendered card order after reload with JavaScript and cookies disabled.

## 2026-11-18 Pass the upstream ownership REST spec

- Select WeLite mode in the upstream harness so the ownership spec uses
  native sign-in and board links. Both upstream cases pass while retaining
  their REST and Mongo assertions.

## 2026-11-18 Pass the upstream dropdown rename REST spec

- Native Chromium checks updated option labels and verifies the selected
  option ID is preserved after reload. All upstream cases pass.

## 2026-11-18 Pass the upstream card assignment REST spec

- Native Chromium checks that member and assignee changes appear after
  reload. All seven REST cases pass, including stale assignments and activity.

## 2026-11-18 Pass the upstream REST write scope spec

- Native Chromium verifies a wrong-list delete leaves the card and its
  checklist visible, and the valid delete removes both.

## 2026-11-18 Pass the upstream checklist REST spec

- Native Chromium shows the real checklist and its item after an incorrectly
  scoped REST read returns 404 and the card is reloaded.

## 2026-11-18 Pass the upstream People login-status REST spec

- Native Chromium verifies enabled and disabled login states on reload and
  confirms that a missing-user update leaves the People row unchanged.

## 2026-11-18 Pass the upstream organization and team feature specs

- Native Chromium verifies both feature tables after successful and rejected
  REST updates. All eight People cases pass against linked shared storage.

## 2026-11-18 Show organization and team features in People

- Render the organization and team feature flags on the native People page
  using the same public projection as the administrator REST list routes.
  Verify that REST updates appear after a cookie-free reload.
  Chromium checks both tables with JavaScript and cookies disabled and
  confirms that a missing-record update leaves the flag unchanged.

## 2026-11-18 Preserve language on dropdown form errors

- Show a localized HTML error and a return link to the card for rejected
  submissions. Verify Arabic direction and language without cookies.

## 2026-11-18 Edit dropdown values with native card forms

- Card editors can change assigned single-select fields without JavaScript
  or cookies. Reject missing options and replayed submissions, and verify
  field, card and option scope inside the write transaction.
  Chromium verifies that removing another option preserves the selection,
  and that choosing a replacement updates the native minicard.
  When the selected option is removed, the form starts blank and keeps the
  stored value until the editor explicitly chooses a replacement.

## 2026-11-18 Show custom fields on the native card page

- Show permitted values and current dropdown labels to card editors. Honor
  the board setting that hides custom fields on cards.

## 2026-11-18 Localize checkbox values on minicards

- Show localized Yes or No for a stored checkbox value, including false.

## 2026-11-18 Show dropdown option names on native minicards

- Resolve current option names for single and multiple selections in stored
  order. A renamed option appears after reload and its text is HTML-escaped.
  Chromium verifies a Mongo-backed option rename with JavaScript and cookies disabled.
  It also verifies a definition rename and confirms a rejected update leaves
  the accepted name and choice intact.
  A successful definition deletion removes the field from the minicard.

## 2026-11-18 Show custom fields on native minicards

- When enabled by the board, show permitted nonblank scalar field values
  and optional definition labels. Read the policy and values in one
  snapshot. Verify that REST label changes appear after reload and that
  read-only members cannot see admin-only fields.

## 2026-11-18 Add a Windows webhook resolver runtime check

- Compile the resolver probe for Windows x86 and amd64 and support running
  it with a configured runtime. The same probe passes on native Linux.

## 2026-11-18 Stream native multipart attachments into storage

- Copy from the temporary multipart file in bounded chunks. Keep the same
  file size, metadata transaction and file cleanup on failed registration.
  Chromium verifies a 262,400-byte file through upload, download and deletion.

## 2026-11-18 Check the Windows resolver imports

- Verify the Winsock startup, lookup, result disposal and cleanup imports
  in all eight Windows cross-builds.

## 2026-11-18 Verify native attachment upload and deletion together

- Upload a real file and delete its card via native HTML selection. Verify
  the FerretDB record retains its metadata and gains typed deletion markers,
  with one activity and a history entry whose hash matches the stored record,
  and the original file remains downloadable through the authorized API. The
  full shared CLI suite at `b20099e` also passed the four-byte upload and
  deletion scenario.

## 2026-11-18 Verify card attachment upload in Chromium

- Upload a file with a Unicode name through the native card form, then
  download and compare its bytes with JavaScript and cookies disabled. The
  linked and CLI shared-storage checks also verify the attachment metadata
  through FerretDB.

## 2026-11-18 Upload attachments from the native card page

- Card editors can submit a multipart file using the HTML form. Upload
  uses a one-use action token bound to the card and redirects back to the
  card without setting a cookie. Verify guest and read-only refusal, cross-card refusal, replay refusal
  exact downloaded bytes, and preservation of Arabic through the redirect.

## 2026-11-18 Share attachment persistence with the card upload work

- Extract the filesystem write and transactional metadata registration from
  the REST handler. The linked shared HTTP suite verifies existing uploads
  and cleanup on metadata failure.

## 2026-11-18 Translate the username caption during enrollment

- Reuse the translated username label beside the account name on the
  authenticator setup screen.

## 2026-11-18 Explain required enrollment in the selected language

- Use WeKan's two-factor requirement message after account creation.

## 2026-11-18 Translate enrollment restart links

- Retain the selected language on the setup links after failed credentials
  or an invalid confirmation code.

## 2026-11-18 Translate the enrollment confirmation heading

- Use the translated six-digit prompt as the heading and retry page title.

## 2026-11-18 Translate the sign-in link to two-factor setup

- The sign-in form uses the translated setup link and retains its resolved
  language when opening enrollment.

## 2026-11-18 Translate the registration link to two-factor setup

- The required-enrollment link uses the translated setup title and carries
  the selected language on the account-created page.

## 2026-11-18 Translate the two-factor setup heading

- Use the existing WeKan setup title across the initial, retry and
  confirmation-code setup screens. Verify the Arabic heading and the
  Chromium flow with JavaScript and cookies disabled on both backends.

## 2026-11-18 Translate successful two-factor enrollment

- Use WeKan's translated success message as the document title and heading.
  Verify Arabic enrollment and the cookie-free sign-in link on both SQLite
  backends.

## 2026-11-18 Verify the current embedded build on emulated Linux amd64

- At `427177f`, the embedded HTTP suite passes in QEMU on both SQLite
  backends, including the expanded locale catalog, translated errors and
  directory-free initialization. The CLI run uses the host SQLite executable.

## 2026-11-18 Verify bulk card attachment cleanup in Chromium

- After a bulk REST delete, both cards disappear on reload and their files
  disappear from the active attachment list. A sibling attachment remains
  downloadable with its original bytes. Deleting its card individually then removes
  the sibling attachment from the active list. The linked and CLI shared
  HTTP suites both passed these Chromium checks.

## 2026-11-18 Verify board ownership transfer in Chromium

- With JavaScript and cookies disabled, the target user can still see the
  card on a board where they have ordinary membership after reload.

## 2026-11-18 Transfer administered boards through the user API

- Implement the site-admin `takeOwnership` action. Transfer the target's
  board-admin memberships in one transaction and return board IDs and
  titles in board order. Ordinary memberships remain intact and a repeat
  returns an empty array. An interrupted transfer leaves both boards unchanged.

## 2026-11-18 Verify REST login changes in the native People panel

- The server-rendered People row reflects REST disable and enable requests
  after reload, and a missing-user update leaves the row unchanged. Check
  the stored flag and cookie-free response on both SQLite backends.

## 2026-11-18 Verify shared HTTP on CLI SQLite

- The full shared storage HTTP suite at `a9d7254` passed using CLI SQLite
  and the companion FerretDB server. The run covered Mongo/HTTP persistence,
  REST permissions and Chromium card workflows with JavaScript and cookies
  disabled.

## 2026-11-18 Translate the authenticator retry message

- Use WeKan's invalid-code translation in the native confirmation form.
  Verify the Arabic error and both retry actions through the cookie-free
  enrollment flow on linked and CLI SQLite.

## 2026-11-18 Translate authenticator setup prompts

- Reuse WeKan's translations for the manual-entry caption and six-digit
  confirmation prompt in the native enrollment form. Verify the Arabic
  prompts through the cookie-free setup flow on both SQLite backends.

## 2026-11-18 Associate translated enrollment labels with their inputs

- Give the username, password and one-time code native HTML labels. Verify
  the Arabic labels and the cookie-free enrollment flow on both SQLite
  backends.

## 2026-11-18 Verify narrow HTML4 board navigation in Linux NetSurf

- NetSurf 3.11 at 320×480 displays the minimap highlight and moves the
  viewport when the next marker is clicked, with JavaScript disabled.

## 2026-11-18 Localize missing page responses

- Use the existing page-not-found translation for the HTML title and body.
  Embedded HTTP tests check locale direction, 404 status and cookie-free
  responses on both SQLite backends.

## 2026-11-18 Cross-build the expanded language catalog

- The 245-language catalog cross-build passed for disk and embedded WeLite on
  Linux amd64 and Windows x86 and amd64, using both SQLite backends. Linux armhf
  and armv7 also passed the disk and embedded CLI build checks. These checks
  inspect the executable format and platform metadata. Runtime verification
  on Windows and ARM remains open.

## 2026-11-18 Localize HTML card and attachment 404 pages

- Use WeKan’s card-not-found translation and the existing attachment label.
  Embedded tests verify the HTTP status, language and direction with
  JavaScript and cookie-free requests.

## 2026-11-18 Finish the installed locale placeholder audit

- Correct the 397 remaining entries using current WeKan translations with
  identical English source and matching argument inventories. Add a test
  for the full installed catalog.

## 2026-11-18 Restore Arabic and Tamazight activity arguments

- Repair 160 named activity messages. Retain Arabic wording when the old
  arguments identify their source tokens and use current WeKan translations
  for ambiguous or wrong-language wording.

## 2026-11-18 Restore checklist activity arguments

- Fix 50 checklist and checklist-item activity strings in 35 catalogs.
  Preserve the checklist, item and card arguments required by the source.

## 2026-11-18 Restore comment arguments in translated activities

- Restore the missing comment argument in 45 edit and delete activity
  strings across 24 catalogs.

## 2026-11-18 Restore numbered translation placeholders

- Restore protected tokens in 515 entries across eight catalogs. Preserve
  the surrounding translated prose and verify argument inventories against
  English.

## 2026-11-18 Install 91 more language catalogs

- Add the remaining WeKan language identities with portable filenames,
  native names and direction metadata. Import the WeLite English key
  inventory and use English when a source value is missing or has
  incompatible placeholders.

## 2026-11-18 Correct another 80 Persian phrases in the Arabic catalog

- Match Persian vocabulary and the Persian catalog to find wrong-language
  entries that use shared letters. Use current WeKan Arabic translations
  and verify their placeholder inventories.

## 2026-11-18 Correct Persian entries in the Arabic catalog

- Replace 117 wrong-language entries with current WeKan Arabic translations.
  Preserve the English source’s placeholder tokens.

## 2026-11-18 Recover attachment history after an occupied writer gate

- A repeated attachment DELETE can append deferred removal history using
  the original deletion date, actor and batch. An existing removal row for
  that attachment and batch is retained.

## 2026-11-18 Append attachment removals to shared change history

- Record direct and cascaded removals with their batch, actor and original
  filename in the existing board hash chain when its writer gate permits.

## 2026-11-18 Retain shared attachments after HTML selection deletion

- Mark attachments from selected cards, lists and lanes in the same
  transaction as selection deletion. Preserve their bytes for recovery and
  omit them from live listings.

## 2026-11-18 Retain shared attachments after REST card deletion

- Single and bulk card deletion mark the card’s active attachments under one
  batch in the card deletion transaction. Preserve file bytes and leave
  earlier deletion markers intact.

## 2026-11-18 Retain shared files after REST attachment deletion

- Record a typed deletion date, actor and batch. Clear the card cover and
  record a deletion activity in the same transaction. Keep the attachment
  metadata and bytes available for recovery.

## 2026-11-18 List REST attachments by board, lane, list or card

- Support the shorter WeKan attachment listing paths. Verify board and
  resource ownership and omit records marked deleted in shared storage.

## 2026-11-18 Verify foreign-card dependency route scope

- Exercise foreign-card dependency GET, POST, PUT and DELETE requests in the
  native scope suite, including rollback-free rejection of every request.

## 2026-11-18 Accept binary REST attachment uploads

- Accept octet-stream uploads with query-string metadata alongside JSON
  base64 uploads. Recheck board and resource scope when recording the
  attachment, and clean up the staged file if registration fails.

## 2026-11-18 Download attachments from HTML card details

- Show active attachments for signed-in viewers. Downloads use the browser
  session in the link and verify the board and card before sending file bytes
  with the stored filename.

## 2026-11-18 Stream raw REST attachment downloads

- Serve exact attachment bytes when callers request `raw=1`. Keep the
  base64 JSON format for existing callers. Both formats check board access
  and return 404 if the stored file is missing.

## 2026-11-18 Show subtasks on HTML card details

- Link to active subtasks on the same board. Chromium verifies that a
  REST-created subtask appears after reload and disappears when archived,
  with JavaScript disabled and cookies stripped.
- Card GET returns the saved parent ID when its board is readable.

## 2026-11-18 Show members and assignees on HTML card details

- Show the usernames assigned to the card in separate lists. Chromium
  verifies that REST additions and removals appear after reload with
  JavaScript disabled and cookies stripped.

## 2026-11-18 Correct Arabic board and spent-time labels

- Use the Arabic values from WeKan’s current catalog. Verify both labels
  on the right-to-left HTML card page in Chromium.

## 2026-11-18 Show spent time and overtime on HTML card details

- Render the saved hours with the appropriate heading when the board permits
  spent time. Chromium verifies JSON and form REST changes after reload with
  JavaScript disabled and cookies stripped.

## 2026-11-18 Open card checklists from the HTML board

- Click a card title to read its description, checklists and items without
  JavaScript or cookies. Check board and card scope before rendering.
- Verify that a failed REST checklist lookup leaves the real checklist and
  items visible after reload.

## 2026-11-18 Verify REST card ordering in Chromium

- A REST sort value of zero is readable through the API and moves the card
  ahead of its sibling after reload with JavaScript disabled and cookies
  stripped.

## 2026-11-18 Honor custom roles in REST dependency edits

- Check shared custom role write and move-card capabilities during dependency
  edits. Respect assignment scope and retain saved membership flags when the
  role definition is removed.

## 2026-11-18 Support legacy dependency targets in REST

- Read bare BSON string targets with default styling. Edit or delete the
  selected row while retaining untouched siblings. Reject ambiguous duplicates
  and preserve BSON lookalikes. Allow a first dependency in a null array.

## 2026-11-18 Verify REST card archive and restore in Chromium

- With JavaScript disabled and cookies stripped, the board hides archived
  cards and shows restored cards after reload. Unauthenticated and repeated
  archive or restore requests are rejected.

## 2026-11-18 Verify wrong-list card deletion in Chromium

- With JavaScript disabled and cookie headers stripped, a wrong-list REST
  delete keeps the card visible and its checklist readable. Deletion through
  the correct list removes both records. A repeated delete returns 404.

## 2026-11-18 Add REST board domain routes

- Site administrators can read the dedicated domains endpoint. Authorized
  board reads include their domains. Board or site administrators can add and
  remove domains within a guarded transaction.
- Normalize encoded domain names on deletion, preserve sibling domains, and
  return the upstream JSON 404 for missing entries.

## 2026-11-18 Add REST card dependency routes

- Read card dependencies and board dependency lines. Create, update and delete
  structured entries with board and card scope checks. Re-adding a target
  updates its existing entry.
- Pass upstream dependency CRUD and unauthenticated-request cases on both
  linked and CLI SQLite.

## 2026-11-18 Add audited administrative REST token issuance

- Issue a bearer for an active account through `POST /api/createtoken/:userId`
  when a site administrator supplies a reason. Store the impersonation audit
  record in the same transaction as the bearer and its shared resume entry.
- Pass the three upstream REST token issuance and revocation cases.

## 2026-11-18 Add administrative REST token revocation

- Return a JSON 404 for missing users. Revoke all sessions or one shared
  stored hash with a transactional site-admin check and secret-free responses.

## 2026-11-18 Require administrators for REST board renames

- Require active board administration or site administration. Recheck
  permission and the stored title within the same write transaction.

## 2026-11-18 Scope REST swimlane deletion and roll back failures

- Return the upstream JSON 404 for missing, foreign or already-deleted
  swimlanes. Delete the lane and its cards in one transaction.

## 2026-11-18 Verify plain-text descriptions in both board downloads

- The browser and HTTP export fixtures check that formatted card text
  becomes plain text and script content is omitted. The stored
  description remains intact.

## 2026-11-18 Verify both board export links in Chromium

- Download both JSON variants without JavaScript or cookies. Verify
  the attachment metadata in each and the exact file bytes in the
  variant that includes files.

## 2026-11-18 Verify REST webhook changes in the HTML settings page

- Chromium checks that a reload reflects accepted edits and deletion,
  preserves rejected changes, and leaves sibling webhooks intact.

## 2026-11-18 Manage webhooks through HTML forms

- Board admins can create, edit and delete webhooks without JavaScript or
  cookies. Form tokens bind the action to the board and integration.

## 2026-11-18 Render outgoing webhook settings without JavaScript or cookies

- Show board admins the current webhook settings from native and shared
  stores. Link the page from the board and reflect REST mutations on reload.

## 2026-11-18 Resolve webhook destinations through Winsock on Windows

- Apply the public IPv4 and IPv6 destination policy to Winsock results.
  Verify resolver imports in x86 and AMD64 builds for both SQLite backends.

## 2026-11-18 Store REST integrations in native SQLite

- Add board-scoped integration CRUD to native stores. Existing stores
  gain the table on open, and board deletion removes its integrations.

## 2026-11-18 Create and update shared webhook integrations over REST

- Board admins can create integrations and update their destination on
  Linux using validated public HTTP(S) addresses. Preserve typed defaults
  and unrelated fields. The four upstream integration REST cases pass.

## 2026-11-18 Provision fresh strict shared databases through WeLite

- In explicit strict shared mode, initialize a fresh `wekan.db` with the
  same empty-schema guard as normal shared mode. Verify live FerretDB
  discovery and preservation of existing native databases.

## 2026-11-18 Verify strict shared SQLite sidecars with FerretDB

- Exercise both WeLite SQLite backends against FerretDB’s strict driver.
  Verify live short WAL/SHM, cookie-free sign-in and API bearer reuse
  after restarting WeLite while FerretDB keeps the database open.

## 2026-11-18 Check live 8.3 SQLite sidecars on native Linux

- Assert linked SQLite creates `wekan.wal`, `wekan.shm` and a short
  rollback journal. Allow either database backend to run independently
  in the short-filename test suite.

## 2026-11-18 Share wekan.db with FerretDB using normal sidecars

- Verify Mongo and HTTP access to the same `wekan.db` when FerretDB uses
  `dbext=db` and WeLite uses explicit shared mode.
- Refuse a sidecar layout incompatible with the selected filename mode.

## 2026-11-18 Provision new tenants in shared format by default

- Default to a canonical FerretDB SQLite database on compatible
  backends. Preserve explicit native mode, existing native tenants
  and native provisioning on strict short-name builds.

## 2026-11-18 Detect existing canonical shared stores by default

- Activate a registered `wekan.sqlite` when `WELITE_SHARED` is unset.
  Keep native provisioning for empty paths and preserve explicit
  mode selection, the admin registry and ambiguous-file checks.

## 2026-11-18 Verify live discovery of freshly provisioned shared databases

- Verify that a running FerretDB server discovers a new WeLite store
  through Mongo lookup and database listing, then use a Mongo-created
  account for API and cookie-free HTML sign-in.

## 2026-11-18 Provision fresh canonical shared stores through HTTP

- In explicit shared mode, initialize an empty public tenant store at
  `wekan.sqlite` and open it with FerretDB. Preserve existing normalized
  files and refuse ambiguous paths and orphan sidecars.

## 2026-11-18 Verify shared registry errors and repair without restarting

- Verify that Mongo find reports malformed SQLite registration settings
  and reads the new collection once the settings are repaired.

## 2026-11-18 Verify live FerretDB discovery of shared history collections

- Read and list history collections created by WeLite while the same
  FerretDB process runs. The shared HTTP suite requires a build with
  live SQLite registry discovery.

## 2026-11-18 Keep unverifiable regular expressions pending

- Preserve the pending row and chain head when BSON regex patterns and
  options are absent from both hashes after WeKan’s default Mongo read.

## 2026-11-18 Recover coordinated history with additional BSON types

- Hash Long, Timestamp, ObjectId and Binary as WeKan’s Mongo driver
  reads them, then preserve their exact BSON values during recovery.

## 2026-11-18 Recover coordinated reservations with legacy row hashes

- Accept the legacy digest forms WeKan verifies for omitted undefined
  content keys and empty IDs or labels cleaned to null or omitted.
- Require both the pending digest and the row digest before recovery.

## 2026-11-18 Recover coordinated history containing fractional positions

- Match WeKan’s finite double serialization, including shortest decimal
  rounding, exponent cutoffs, subnormal values and negative zero.
- Verify and finalize a pending card position change containing a fraction.

## 2026-11-18 Recover typed coordinated card history reservations

- Validate both WeKan hashes from the stored BSON types and recover
  saved or unsaved reservations with dates, nested objects, arrays and
  safe integers before appending the next list lifecycle row.

## 2026-11-18 Retire expired orphan history writer leases

- Fence claimed rows and retire expired leases whose writer tokens
  are absent from a valid legacy or draining gate.

## 2026-11-18 Retire expired history writers during gate draining

- Recover expired leases and fence their claimed rows in a valid
  draining gate. Preserve the migration ID and keep appends paused.

## 2026-11-18 Recover expired leases in multi-writer legacy gates

- Retire each eligible writer and keep sibling tokens in their
  original order. Defer new history while any writer remains.

## 2026-11-18 Fence claimed rows from expired legacy writers

- Preserve an already written history row or reserve its claimed ID
  with a tombstone before retiring the expired lease.

## 2026-11-18 Retire idle expired legacy history leases

- Remove an expired legacy lease and its writer token together when
  the writer has no claimed row, then append the list lifecycle change.

## 2026-11-18 Recover unsaved coordinated list history reservations

- Insert a validated reserved list lifecycle record and advance the
  coordinated head in one SQLite transaction.

## 2026-11-18 Finish saved list history reservations

- Advance the coordinated head when a validated list lifecycle
  reservation already has its exact row in shared history.

## 2026-11-18 Append list history through an idle legacy writer gate

- Allow a list lifecycle change to extend the legacy history chain when
  the WeKan writer gate is valid and idle throughout the SQLite transaction.

## 2026-11-18 Verify HTML4 board navigation in Linux NetSurf

- Verify minimap color and viewport navigation in NetSurf 3.11 at
  640×480 with JavaScript disabled and a fresh browser profile.

## 2026-11-18 Verify HTML4 board navigation in Linux Dillo

- Run Dillo 3.0.5 at 640×480 and 320×480 with cookies denied. Verify that the
  minimap renders the current color and that clicking the next cell
  moves the viewport and the highlight.

## 2026-11-18 Verify the embedded amd64 SQLite CLI process

- Pass the embedded HTTP suite under QEMU with both the WeLite binary
  and the SQLite CLI running as amd64 code.

## 2026-11-18 Verify embedded amd64 boards under QEMU

- Verify RTL HTML4, directory-free bootstrap, and clean shutdown on
  both embedded SQLite backends. The linked build uses amd64 SQLite.

## 2026-11-18 Verify HTML4 boards in embedded deployments

- Test an RTL HTML4 board from a copied standalone executable on both
  SQLite backends. Recheck disk and embedded Linux amd64 and Windows
  x86 and amd64 cross-builds.

## 2026-11-18 Use HTML 4.01 on the standalone board

- Declare HTML 4.01 Transitional for board pages and give HTML4 pages a
  device-width viewport. Verify narrow board navigation in Chromium.

## 2026-11-18 Show card spent time on the HTML board

- Render recorded hours with the translated spent-time or overtime
  label. Respect the board's minicard visibility setting.

## 2026-11-18 View subtasks on the HTML board

- Open or close a card's same-board subtask list with an ordinary link.
  Preserve the board view and session without JavaScript or cookies.
  Verified opening and closing in Chromium with both disabled.

## 2026-11-18 Update shared organization and team flags in bulk

- Let site administrators set one feature flag across the selected
  collection in a single transaction and return the number of records.

## 2026-11-18 List shared organization and team features through REST

- Return organization and team names and feature flags to site
  administrators. Treat missing flags as false.

## 2026-11-18 Update shared organization and team features through REST

- Let site administrators update shared template, membership propagation,
  and authentication sync flags on existing shared organizations and teams.
  Reject missing records and preserve unrelated stored settings.

## 2026-11-18 Manage account login through REST

- Let site administrators enable or disable a user's login. Disabling
  revokes sessions, protects the acting administrator from self-lockout,
  and returns account status without authentication secrets.

## 2026-11-18 Update shared integration settings through REST

- Let board administrators edit integration titles, enabled flags, and
  activity selections atomically while preserving unrelated fields.

## 2026-11-18 Read and delete shared integrations through REST

- Scope integration reads and deletes to the requested board. Hide tokens
  on reads and restrict webhook URLs and deletion to administrators.

## 2026-11-18 Verify upstream API regressions on SQLite CLI

- Pass twelve unchanged WeKan API cases covering assignment removals,
  overtime validation, parent creation, and checklist read scope.
  Document the shared test harness's CLI backend selector.

## 2026-11-18 Honor parent IDs on REST card creation

- Store visible parent card references, validate parent input, and
  refuse missing or inaccessible parents before inserting a card.

## 2026-11-18 Match REST card description validation

- Clear card descriptions with a null or empty value. Reject invalid
  description types before applying any part of the card update.

## 2026-11-18 Record REST card assignment additions

- Store member and assignee addition activity with the target username
  in the same transaction as the assignment. Repeated adds are idempotent.

## 2026-11-18 Record REST card assignment removals

- Record member and assignee removals atomically, including stale
  assignments to deleted accounts. Repeated removals leave history
  unchanged. Match upstream card scope and inactive-member errors.

## 2026-11-18 Preserve zero and fractional REST card sort values

- Store and return numeric sort values for JSON and form edits, including
  zero. Reject invalid sort values before applying any card edits. A regression checks the new order in cookie-free HTML
  after loading and reloading the board.

## 2026-11-18 Match checklist read scope errors

- Return the card-scope JSON 404 for a missing or foreign card and the
  checklist-scope JSON 404 for a missing or foreign checklist.

## 2026-11-18 Match REST card overtime validation

- Accept booleans and the strings `true` and `false` in `isOverTime` edits,
  store the canonical `isOvertime` field, and reject invalid requests
  before applying any card edits.

## 2026-11-18 Select upstream REST regression files

- Allow the shared HTTP harness to run named WeKan Playwright specs
  against an isolated WeLite and FerretDB instance.

## 2026-11-18 Restore card covers on board import

- Set the new cover ID when a card's own cover attachment is imported.
  Leave covers unset when their source attachments are unavailable.

## 2026-11-18 Restore attached card links on board import

- Remap linked cards in source order. Omit duplicates, self-references,
  and targets outside the export.

## 2026-11-18 Restore card dependencies on board import

- Remap typed dependencies and legacy string references to the imported
  cards. Omit references to cards outside the export.

## 2026-11-18 Preserve card numbers on board import

- Keep valid source card numbers and fill gaps for missing or duplicate
  numbers. New cards continue above the imported maximum.

## 2026-11-18 Preserve card colors on board import

- Keep palette and custom card colors. Use the default appearance for
  unknown colors.

## 2026-11-18 Open collapsed lists from the HTML board

- Respect stored collapse defaults. Expand and close a list using links
  that preserve the current board view, language, and session.

## 2026-11-18 Preserve shared list collapse on board import

- Store explicitly collapsed or expanded lists and leave the flag unset
  for older exports. Upgrade existing native tenant databases in place.

## 2026-11-18 Preserve list and swimlane settings on board import

- Import list widths, list and swimlane colors, and archived status.
  Use defaults for unsupported colors and out-of-range widths.

## 2026-11-18 Restore card placement in older board exports

- Recover cards with missing lists or swimlanes using the first imported
  list and a compatible swimlane. Create default containers when needed,
  and store attachment locations with their restored cards.

## 2026-11-18 Recover card creation data from board exports

- Prefer matching card creation events for creation dates and mapped
  authors. Fall back to card data when the export lacks usable events.

## 2026-11-18 Preserve scheduling data on board import

- Restore card creation and scheduling dates, elapsed time, overtime and
  archived flags, and the free-text requester and assigner fields.

## 2026-11-18 Import board labels and references

- Copy labels with new board-local IDs and remap references on cards,
  triggers, and actions. Reject dangling label references and collapse
  duplicate assignments on the same card.

## 2026-11-18 Import board custom fields

- Copy board custom-field definitions and settings with new field IDs.
  Keep dropdown option IDs and order so existing selections remain valid,
  and remap card values to the imported definitions in the same transaction.

## 2026-11-18 Map imported card participants

- Apply explicit account mappings to card member, assignee, requester and
  assigner lists. Deduplicate mapped accounts and omit unmapped references.

## 2026-11-18 Map board import authors to local accounts

- Resolve explicit member mappings to enabled local accounts. Preserve
  mapped authorship without giving imported board members active access
  or administrator privileges.

## 2026-11-18 Import board attachment bytes

- Import embedded Base64 files with new attachment IDs and remapped card
  references. Remove staged files if the board import fails.

## 2026-11-18 Import board comments and checklists

- Import comments, checklists, and checklist items with mapped card and
  checklist IDs. Preserve checklist dates and completion. Attribute
  imported comments to the caller until member mapping is available.

## 2026-11-18 Import board structure and workflows over REST

- Import boards, lanes, lists, cards, and shared workflows in one transaction
  with remapped identities. Apply the instance import and board creation
  policies and create the imported board as private.

## 2026-11-18 Record rejected parent references

- Count blocked parent references in the shared security event log without
  recording the hidden card or board identifiers.

## 2026-11-18 Remove owned workflows on board deletion

- Require board administration for REST board deletion and remove owned
  rules, triggers, actions, and webhook rows in the same transaction.

## 2026-11-18 Copy shared board workflows and webhooks

- Copy a board’s rules, triggers, actions, and webhook records with fresh
  identities. Commit them with the board, apply board creation policy, and
  return the new board ID in the WeKan REST response format.

## 2026-11-18 Copy cards over REST

- Reuse the typed clone transaction for card copies, including subtasks,
  checklists, and comments. Validate destination write access, preserve
  comment attribution and creation time, and support zero-based placement.

## 2026-11-18 Delete shared rules over REST

- Remove a board rule and its unused primary or additional workflow parts
  in one transaction. Retain parts referenced by other rules.

## 2026-11-18 Edit shared rules over REST

- Update rule titles, enabled state, and workflow parts in one transaction.
  Preserve existing fields and copy a part when another rule references it.

## 2026-11-18 Create rules over REST in shared storage

- Add board-admin rule creation with typed triggers and actions in one
  transaction. Apply default matching fields to activity-driven triggers.

## 2026-11-18 Read board rules over REST

- Add authenticated board-scoped rule collection and individual reads.
  Embed ordered triggers and actions from the shared workflow snapshot.

## 2026-11-18 Include shared board workflows in JSON export

- Read board rules and their referenced triggers and actions in the same
  snapshot as the board, including additional rule parts.

## 2026-11-18 Include participant identities in board JSON

- Export board participants and activities with an explicit user field
  allowlist. Include usernames and basic names or initials when present.

## 2026-11-18 Download board JSON without JavaScript or cookies

- Add native board links for JSON downloads with and without attachment file
  data. Use the existing browser session and shared export checks.

## 2026-11-18 Export whole boards over REST

- Add authenticated whole-board JSON export through the typed selection
  snapshot. Support omitting attachment file data and enforce custom-field
  access and the shared instance export restriction.

## 2026-11-18 Edit card completion, stickers and locations over REST

- Persist the due-complete checkbox and replace sticker and location arrays
  through card PUT. Validate decorations before writing, generate location
  IDs when absent, and store coordinates as numbers.

## 2026-11-18 Create linked cards over REST

- Create a linked card from an eligible source when `linkedId` is supplied.
  Recheck source and destination write access and placement in the same
  transaction as the linked card and its creation activity.

## 2026-11-18 Create boards over REST

- Create the board, caller ownership and default swimlane in one transaction.
  Honor the shared admin-only creation and private-only visibility settings.

## 2026-11-18 Add and remove board members over REST

- Require board or site administration, accept named roles, and reject
  disabled accounts and mismatched actions. Retain inactive membership for
  reactivation and protect the last active board administrator.

## 2026-11-18 Delete users over REST

- Require site administration and commit account removal with credential
  cleanup. Return the removed ID or a 404 when the user is absent.

## 2026-11-18 List the current user's cards over REST

- Add the authenticated My Cards endpoint with due-date bounds, active board
  membership checks, and the assignee constraint for assigned-only roles.

## 2026-11-18 Read and update board card settings over REST

- Expose board card display flags and aging thresholds. Use board defaults
  for absent settings and require board administration for partial writes.

## 2026-11-18 Merge card labels in REST batches

- Add the board-scoped bulk label route. Validate additions against the board,
  preserve unrelated card labels, deduplicate additions, and report missing
  cards. Pass the site-admin option through the board label creation guard.

## 2026-11-18 Read and edit swimlanes over REST

- Add board-scoped GET and PUT for individual swimlanes. Return the active
  swimlane on GET and validate the title and current write permission on PUT.

## 2026-11-18 Delete REST cards in batches

- Add the board-scoped bulk-delete route with deleted and missing ID lists.
  Single and bulk card removal commit the cascade and one delete activity
  together while retaining earlier activity history.

## 2026-11-18 Create REST cards in batches

- Add the bulk-create route with indexed results, bounded input, placement
  checks, parent visibility, assignment arrays and custom-field defaults.
  Single and bulk REST creates allocate board card numbers in their insert
  transaction from the existing board cards.

## 2026-11-18 Store empty card assignment arrays over REST

- Initialize members and assignees on single-card creation. Explicit clears
  normalize missing or null shared fields to typed empty arrays without
  changing unrelated BSON fields.

## 2026-11-18 Set and clear card dates over REST

- Persist received, start, due and end dates as typed BSON dates in shared
  storage. Clear them with an empty string, null, or the string `null`.
  Live tests verify field removal and preservation on invalid input.

## 2026-11-18 Revoke REST bearer tokens on logout

- Add `POST /users/logout` with single-token and logout-everywhere modes.
  Shared resume tokens and local credentials are revoked in one transaction.
  Default logout preserves other sessions.

## 2026-11-18 Require board administration for REST label creation

- Allow board and site admins to create labels and recheck authorization in
  the write transaction. Match WeKan’s bare JSON label ID, validate the
  color, and reuse existing labels with the same trimmed name and color.

## 2026-11-18 Run upstream REST API specs against WeLite

- Add an opt-in runner that points WeKan’s unchanged REST specs and MongoDB
  fixtures at an isolated WeLite and FerretDB instance. Allow filtering by
  test title when working through parity failures.

## 2026-11-18 Validate coordinated history gates and idle heads

- Check the gate shape and migration UUID and require a numeric version and
  a valid predecessor hash before appending. Live FerretDB coverage checks
  that malformed gate and head data leave the chain unchanged.

## 2026-11-18 Reuse the shared HTTP browser session

- Use the same cookie-free browser session for list restore and the profile
  checks so the fixture stays within the sign-in limit. The linked SQLite
  shared HTTP suite passes end to end.

## 2026-11-18 Verify preservation of occupied history heads

- Exercise a shared list deletion while WeKan owns a pending reservation.
  Confirm that the reservation and history records are preserved.

## 2026-11-18 Append list history to idle coordinated heads

- Verify the WeKan coordinated gate and empty pending slot, then insert the
  list lifecycle record and advance the board head in one SQLite transaction.
  Live FerretDB verifies the new head and its predecessor link.

## 2026-11-18 Append list lifecycle history on shared legacy boards

- Write typed deletion and restore records to shared changeHistory with a
  guarded chain-tip link. Defer to WeKan on boards with a writer gate or
  coordinated head.

## 2026-11-18 Chain native list deletion and restore history

- Record typed lifecycle content and WeKan-compatible hashes in native
  SQLite. Verify the board's current tip before appending and retry a
  concurrent tip change. Shared change-history integration remains open.

## 2026-11-18 Verify WeKan list lifecycle integrity hashes

- Build the canonical list lifecycle hash and compare it with WeKan's
  implementation for delete and restore records. Change-history append
  integration remains open.

## 2026-11-18 Provision position history in shared FerretDB stores

- Create the missing position-history collection using the shared collection
  registry format. Verify typed delete and restore records over Mongo wire
  after restarting FerretDB to refresh its database registry cache.

## 2026-11-18 Persist list position history in native SQLite

- Create the private position-history table when needed and store typed
  deletion and restore records with the same board, actor and batch.

## 2026-11-18 Record shared list deletion and restore in position history

- Append WeKan position-history records when the shared collection exists.
  Preserve the list position, typed dates and deletion batch. Clear redo
  entries for the same actor and board in the history write transaction.

## 2026-11-18 Verify list restore in Chromium without JavaScript or cookies

- Exercise the actual HTML form, confirm the deleted list stays off the
  board until restored, and verify its card returns with the list.

## 2026-11-18 Bind list restore to the displayed deletion batch

- Reject stale restore forms when the list has a different deletion batch.
  Verify tamper refusal and unchanged markers over native HTTP.
- The shared CLI SQLite run also verified BSON restore and rollback.

## 2026-11-18 Restore shared list batches without BSON null markers

- Clear deletion fields with WeKan's unset semantics. Live linked
  FerretDB tests verify byte-exact restore and rollback from the HTML form.

## 2026-11-18 Restore deleted list batches from the HTML board

- Render a restore form for board writers. Bind the action token to the
  board and list, then clear deletion markers for the list and its matching
  card batch in one transaction. The form needs no JavaScript or cookies.

## 2026-11-18 Verify list deletion markers on live FerretDB

- Verify matching BSON date, actor and batch markers on retained lists and
  cards. A failed write restores both source documents byte-for-byte.

## 2026-11-18 Soft-delete lists and their cards through REST

- Mark a list and its live cards with the same deletion batch in one
  transaction. Keep their rows and hide them from board HTML, selection
  and normal REST reads. Failed writes roll back the whole batch.

## 2026-11-18 Store reversible deletion metadata for lists and cards

- Map the WeKan deletion date, actor and batch IDs in fresh native SQLite
  and shared FerretDB models. Upgrade existing native stores concurrently
  without dropping rows. REST soft deletion and undo handling remain open.

## 2026-11-18 Place new REST lists in the requested or default swimlane

- Honor a same-board swimlane and prefer the first active swimlane for
  omitted values. Assign the initial sort from the active list count and
  reject invalid placement without creating a list.

## 2026-11-18 Report list and card change dates through REST

- Return modifiedAt and cardsModifiedAt in the list collection. Include
  archived card changes, normalize valid timestamps to UTC and use null
  when no usable date exists. Stamp list creation, edit and archive changes.

## 2026-11-18 Return active list metadata through REST GET

- Return list color, starred state, timestamps and nested WIP settings.
  Missing, archived and out-of-board lists return the WeKan JSON 404.

## 2026-11-18 Verify list edits against live FerretDB

- Verify list PUT preserves nested BSON WIP values and explicit booleans.
  Invalid color and non-admin WIP edits leave the list unchanged.

## 2026-11-18 Edit list metadata and WIP limits through REST

- Add scoped list PUT for title, color, starred state and WIP limits.
  Validate changes before writing and require board administration for
  WIP changes. Apply the accepted fields in one transaction.

## 2026-11-18 Archive and restore lists through REST

- Add board-scoped archive and unarchive routes with WeKan responses.
  Reject repeated operations without writing. Apply template-list card
  transitions in the same transaction while preserving ordinary list cards.

## 2026-11-18 Change card archive state through REST PUT

- Authorize archive-only PUT by board and card so callers can restore cards
  without the current list ID. Repeated requests preserve the stored row.
- Keep list scope for requests that also change card fields or relations.

## 2026-11-18 Archive and restore cards through separate REST routes

- Add unarchive and make the archive transitions check the current state,
  board and list. Repeated requests return the WeKan JSON 404 without writing.
- Preserve the existing explicit isArchive form behavior.

## 2026-11-18 Match WeKan scoped card GET behavior

- Read an active card from the authorized board and requested list. Return
  the same JSON 404 for missing, wrong-list and archived cards. Global card
  GET continues to return authorized archived cards.

## 2026-11-18 Read a card by ID through the global REST route

- Add authenticated card GET by ID, including archived cards and embedded
  checklists. Resolve the board, verify read access and bind serialization
  to the board that was authorized.

## 2026-11-18 Include checklists in scoped card GET

- Return the card's checklists with ordered items, completion state and
  deadlines. Reuse the checklist collection response builder.

## 2026-11-18 Include items and deadlines in checklist collection responses

- Use the same scoped checklist representation for collection and individual
  GET. Return ordered items, completion state and nullable deadlines.

## 2026-11-18 Verify checklist CRUD with live WeKan-shaped FerretDB documents

- Resolve legacy checklists and items without a redundant board ID via their
  parent card. Keep rejecting records that explicitly name another board.
- Verify native BSON dates, deadline clearing and item cascades through live
  shared HTTP.

## 2026-11-18 Store checklist-item deadlines through REST

- Accept deadlines when adding or updating an item and include them in item
  GET. Keep omitted values unchanged and clear deadlines on JSON null.
- Apply title, completion and deadline updates together. Return the item ID
  from PUT and report storage errors.

## 2026-11-18 Create checklist deadlines and ordered items through REST

- Validate the checklist deadline and initial items before writing. Create
  the checklist and its items in one transaction and report storage failures.

## 2026-11-18 Update checklist titles and deadlines through REST

- Add scoped checklist PUT with atomic title and deadline validation.
  Normalize timezone offsets to UTC, leave omitted values alone and clear
  deadlines on explicit JSON null. Checklist GET includes deadline fields.

## 2026-11-18 Store checklist and checklist-item deadlines

- Add nullable deadline columns to fresh and legacy native SQLite stores.
  Verify concurrent upgrades, preserved rows and refusal of incompatible columns.
- Map the new columns to typed dates in the shared FerretDB model. Checklist
  deadline API handling remains open.

## 2026-11-18 Delete a checklist through the card REST API

- Register scoped checklist DELETE and return the WeKan JSON response.
  Checklist items cascade within the transaction. A storage failure rolls
  back the deletion, and an unrelated checklist remains unchanged.

## 2026-11-18 Select a SQLite backend for shared HTTP tests

- Label each backend pass and allow targeted linked or CLI runs. The default
  still exercises both backends.

## 2026-11-18 Match the WeKan custom-field GET error

- Return HTTP 404 with the WeKan JSON error when a custom field is missing or
  outside the requested board. Verify the body before and after deletion.

## 2026-11-18 Update and delete multi-board custom fields

- Require field write access on all bound boards and recheck the binding set
  during the transaction. Backfill and deletion cover the authorized boards.
- Native and live shared HTTP coverage verify refusal without data changes when
  one board is archived and verify cleanup across both boards after authorization.

## 2026-11-18 Remove scoped activity when deleting a custom field

- Delete activity records for the field on the authorized board in the same
  transaction as the definition and card values. Preserve sibling activity and
  roll back all three on a failed definition write.

## 2026-11-18 Backfill always-on custom fields on existing cards

- Enabling always-on for a single-board definition fills missing values with
  null on existing board cards. Assigned values and cards on other boards are
  left in place. The definition update and backfill roll back together.

## 2026-11-18 Reconcile implementation and platform documentation

- Document the current tenant layout, authentication, SQLite modes and build entry
  point. Describe the verified Chromium workflow and separate platform runtime
  coverage from cross-build checks.
- Document the custom-field REST routes and remaining compatibility limits.

## 2026-11-18 Archive completed implementation checklist items

- Audit the current implementation and record the remaining work (2026-11-16).
- Move lists up/down across swimlanes, preserving their cards and board boundaries.
- Enforce tenant-local administrator permissions on every Designer endpoint.
- Separate reserved-host Global Admin domain management from tenant administrators.
- Finish Designer page listing, creation, editing, disabling and deletion.
- Finish Designer widget add/edit/delete, options and bounded layout controls.
- Honor widget row/column spans and required inputs in published pages; add cell sort arrows.
- Make Designer imports validate atomically against the same page/widget rules.
- Report CLI SQLite failures and preserve UTF-8 text, delimiters, quotes and line endings.
- Render authorized board/list/swimlane/card data with the shared selection form.
- Implement selected-item Edit/Save, confirmed Delete, Clear and Export actions.
- Implement deep selected-item Clone with remapped child IDs and attachment copies.
- Add shared board read/write checks, validate move selections and safe return URLs.
- Validate API child routes against their board/parent chain and block unrestricted assignment roles.
- Validate API body label/member/assignee/author IDs before atomic writes.
- Enforce disabled-account denial/revocation, session identity/credential binding, idle expiry and atomic action counters.
- Use cryptographic token hashes/MACs, durable API credential/tenant binding and trusted-proxy client-IP handling.
- Remove weak entropy fallback; verify native Linux and portable one-use SQLite stocks (both backends).
  Windows APIs and retro hardware remain part of the cross-platform verification below.
- Add the board minimap, coordinates and occupied/current-position indicators.
  Empty lanes now have clickable/highlighted X 1 map positions and vertical neighbors; no-swimlane boards normalize to X 1/Y 1. Linked/CLI HTTP and no-JS/no-cookie Chromium cover middle/last empty-lane round trips, LTR/RTL bounds, locale continuity and unchanged board content.
- Add optional card drag/drop, checked-card groups and simultaneous pointers through the shared move endpoint.
- Align tenant/file/temp paths with DOS 8.3 and Weddy files/db layout; verify strict SQLite sidecars, framework upload scratch and offline legacy migration.
- Verify fresh native linked/CLI SQLite installs with HTTP and no-JS/no-cookie Chromium workflows.
  Common response initialization now advertises the pinned FPC server's one-request connection closure. Both backends pass mixed-status/EOF/pooled-client checks and shutdown/restart/integrity tests; an isolated committed-source transport patch also passes all eight Windows build variants. Windows/retro runtime acceptance remains in the cross-platform checklist.

## 2026-11-18 Initialize automatic fields on new API cards

- Add explicit null values for board-scoped automatic and always-on definitions.
  Native and shared storage commit those values together with the card.
- Exercise untouched manual fields and complete card rollback when initial field
  insertion fails. Backfilling existing cards remains open.

## 2026-11-18 Verify the board with Chromium cookies and JavaScript disabled

- Block first-party cookies in a temporary Chromium profile and prove that the
  browser rejects Set-Cookie, omits Cookie and leaves inline JavaScript dormant.
- Exercise selection movement, the rendered HTML4 minimap highlight, viewport
  navigation and layout at 320, 768 and 1920 pixels with native linked and CLI SQLite.

## 2026-11-18 Update single-board custom-field definitions through the API

- Validate proposed fields before any write and commit the definition change
  together with settings replacement. Explicit false values persist and
  omitted or unsupported keys leave their fields unchanged.
- Preserve the distinction between omitted, empty and populated dropdown
  arrays. Exercise all three states and failure rollback in native and shared
  live HTTP tests.
- Follow the current WeKan wrong-board 404 contract. Multi-board definition
  edits and automatic card updates remain open.

## 2026-11-18 Delete single-board custom-field definitions through the API

- Return the WeKan JSON error for missing and out-of-scope fields.
- Delete the definition and its scoped card values atomically. Preserve sibling
  fields and their values, including typed data in shared storage.
- Refuse multi-board definitions at this board-scoped route. Activity cleanup
  and multi-board deletion parity remain open.

## 2026-11-18 Append dropdown options through the scoped API

- Append options in request order with server-generated IDs. Missing or non-array
  input and arrays containing only nonstrings preserve the definition unchanged.
- Support JSON and form-encoded JSON arrays. Initialize omitted arrays and retain
  existing options and unrelated settings in both native and shared storage.
- Check field write access before and during the transaction. Roll back the batch
  and timestamp if an option fails to persist.

## 2026-11-18 Match dropdown mutation authorization and missing-item replies

- Return the WeKan JSON error for missing options and out-of-scope fields.
- Apply field write policy to dropdown mutations before and during the transaction.
  Regular members can edit unprotected options and board administrators can edit
  protected options.

## 2026-11-18 Rename dropdown options without losing typed data

- Add PUT on the scoped dropdown-option route. Resolve the exact option ID,
  validate JSON/form string names and reject invalid/duplicate input. A missing
  name is a successful no-op without timestamp or source changes; replies name
  the option, matching the maintained API.
- Share typed parent/board/item and transaction-time permission/binding guards
  with deletion. Rename the exact current key rather than a remembered array
  index; update modifiedAt atomically and preserve option order, unknown typed
  siblings and existing card assignments.
- Shared explicit name writes establish a BSON string even when a legacy Regex
  has the same plain rendering. Keep the complete sibling schemas and verify the
  final stored name/type before commit; post-write type injection rolls back.
- Normal/checked kernel tests cover same-text type repair with retained Long
  metadata. HTTP regressions cover JSON/form Unicode/newlines, reserved IDs,
  absent-name no-op, invalid/missing refusal, exact BSON and failure/revocation/
  type-injection rollback, alongside existing option-delete cases.
- Option append and full definition edit/delete/automatic-card lifecycle remain
  unfinished.

## 2026-11-18 Delete dropdown options through the scoped API

- Add DELETE `/api/boards/:boardId/custom-fields/:customField/dropdown-items/:dropdownItem`.
  Resolve the exact once-decoded option identity under its canonical definition
  and board link; missing/foreign resources return 404, malformed IDs return 400,
  and ambiguous typed source keys deny deletion.
- Recheck current board-write permission, typed parent/item identity and shared
  model/relation/view bindings inside the transaction. Update modifiedAt and
  delete the option atomically; later account revocation or storage failure rolls
  all changes back. The response names the custom-field definition.
- Retain other options, their array order and unknown BSON data, and leave card
  assignments untouched, matching the maintained API. Removing the last option
  retains an explicit empty array on native and shared stores.
- Normal/checked route tests cover the new key. Native/shared HTTP regressions
  cover quoted Unicode/plus/percent IDs, repeated/missing/malformed deletion,
  retained assignments/empty arrays, typed siblings and post-mutation failure/
  revocation rollback. Shared cases exclude Regex key/board lookalikes and refuse
  mixed duplicate keys without mutation. Checked shared tests and full native HTTP
  suites pass on both backends; targeted native checks also cover legacy populated
  definitions whose presence marker is still zero.
- Option rename/append, definition edit/delete and automatic-card behavior remain
  separate unfinished lifecycle work.

## 2026-11-18 Create dropdown definitions atomically

- Definition POST now accepts optional `settings.dropdownItems` in JSON and form
  settings. Validate arrays of `_id`/`name` string objects, nonempty identities and
  names, unique case-sensitive IDs, UTF-8 and recursive JSON. Reject malformed,
  duplicate and extra item fields instead of dropping them.
- Preserve omitted, explicitly empty and ordered populated arrays. Native stores
  use their presence bit and item sort positions; shared stores retain canonical
  BSON `_id`/`name` objects in array order without adding SQL-only sort fields.
- Missing-only managed-array initialization refuses existing/null/invalid parents.
  Append preserves omitted optional fields and typed siblings; ordinary SQL
  relation inserts retain their existing projection behavior.
- Create the definition, board link, array/items and activity in one guarded
  transaction. Shared source/descriptor/view bindings are pinned around the writes;
  canonical unambiguous parent identity is required before initialization.
- Normal/checked parser and kernel regressions pass. HTTP tests cover JSON/form,
  missing/empty/ordered/case-distinct arrays, exact BSON/GET round trips, invalid
  input and complete rollback after the second item write or later activity failure.
  Checked live shared tests pass on both backends, including binding-change and
  duplicate-parent injection rollback. Full native HTTP suites pass on linked
  and CLI backends.
- Definition edit/delete and automatic-card policies remain unfinished.

## 2026-11-18 Preserve native optional dropdown-array presence

- Native custom-field definitions now retain an explicit dropdown-array presence
  bit. Definition GET can distinguish an omitted array from an explicitly empty
  one, including after its final item is removed; existing ordered item rows still
  imply presence without changing legacy data.
- Fresh stores include the constrained bit; existing native stores gain it through
  an additive, concurrent-safe tenant-open upgrade. Shared/foreign stores, views,
  incompatible columns and invalid values are refused without replacing data.
- Normal/checked linked/CLI regressions cover omitted/empty/ordered arrays,
  retained emptiness, concurrent upgrades and refusal cases. Existing native
  settings/policy upgrade regressions and full native HTTP suites pass on both
  backends.
- This is groundwork for dropdown definition creation. API dropdown payloads remain
  refused until managed-array initialization and atomic creation are implemented;
  shared BSON keeps its existing source-level missing/empty distinction.

## 2026-11-17 Collect clone/export graphs in one read snapshot

- Pin clone/export graph collection to one read-only SQLite transaction, covering
  root resolution, metadata, relation rows and typed source/audit captures. End
  the read before file preparation, current permission checks and clone writes;
  retain existing metadata and transaction guards for those later phases.
- Gate cached database handles while a snapshot is active. Linked reads use the
  existing handle; CLI reads keep one private read-only process and transaction,
  using bounded CSV streaming and private per-query scripts rather than copying
  the tenant database or spawning a connection for every graph query.
- Frame private CLI responses with one secure nonce per snapshot and a query
  counter. Reject transaction control, writes and extra statements; incomplete
  responses/failed SQL deny collection and release the child/transaction. Restore
  live handle behavior after closure, validation failure and exhaustion.
- Normal/checked tests cover independently committed WAL data/schema changes,
  nested begin refusal, SQL/handler failures, quoted UTF-8 paths, handle gating,
  reuse and cleanup. Portable no-OS-random tests verify one stock block per CLI
  snapshot, no per-query consumption and safe exhaustion.
- A live test writer commits board/card changes between graph reads: export and
  clone retain the original consistent version while live sources keep the new
  data. File-byte stability, authorization lifetime and later mutation consistency
  remain separate work; collection consistency alone does not establish full
  clone/export lifecycle parity.
- Full native/shared HTTP suites pass on both backends, alongside normal/checked
  database streaming, snapshot, field-policy and entropy tests. Final checked
  shared export/relation/concurrent-writer tests pass on both backends. Eight Windows
  x86/x64 linked/CLI disk/embedded variants cross-build; Windows execution remains
  unverified.

## 2026-11-17 Keep embedded relation identities inside clone/export scope

- Scope selected board labels, card members/assignees/labels/custom values/
  dependencies and definition board/dropdown links against their actual owned
  BSON parent and embedded keys. Regex/ObjectId/numeric renderings cannot gain
  string-reference authority; duplicate logical keys, including mixed-type
  shadows and dependency defaults, deny collection instead of choosing one row.
- Preserve missing/null dependency-type defaults and existing typed clone copies.
  Require SQL root identity/link projections to remain text as well as matching
  a canonical BSON string, closing numeric-cast projection lookalikes.
- Validate compiled relation descriptor shape and parent ID mapping; pin relation
  model/version, parent collection settings and root/relation view SQL through
  collection and clone/export guards, including empty relation sets. Card relation
  owners are rechecked against the canonical board scope in their read query.
- Normal/checked linked/CLI tests cover 282 TEXT/JSONB relation cases and 44 root
  scope cases, with actual indexed owner probes, descriptor/view/epoch changes,
  nested dropdown keys and native compatibility. Live tests verify filtering,
  duplicate refusal, exact source/clone arrays and relation-epoch rollback.
- Full native HTTP, normal shared clone/export and final checked shared relation
  tests pass on both backends. Eight Windows x86/x64 linked/CLI disk/embedded
  variants cross-build; Windows execution remains unverified.
- Ordinary root edit/save/delete forms retain their existing legacy-array behavior;
  a title editor remains available when a copy/export would reject an ambiguous
  relation. Other legacy forms, noncopy relation surfaces and graph-wide
  snapshot/lifecycle parity remain open.

## 2026-11-17 Stream export source validation with bounded row buffering

- Add a row-scan database API and consume complete card/definition validation
  batches one row at a time. Keep one SQL statement per batch, source ownership
  and cardinality guards, full BSON/settings validation and stored-flag checks.
  The bootstrap CLI still works with plain SQLite without a new extension.
- Linked scans finalize their statement on SQL or handler failure. CLI scans
  decode CSV incrementally, preserving UTF-8, quotes and embedded line endings;
  drain stdout/stderr concurrently, reject malformed/incomplete output and child
  failures, and remove private SQL scratch files. Rows remain provisional until
  the whole scan succeeds; no partially validated batch authorizes export.
- Normal/checked linked/CLI tests cover chunk boundaries, empty fields/results,
  SQL/handler errors, continued database use, pipe pressure and scratch cleanup.
  On Linux, both backends validate over 128 MiB of complete card sources/native
  settings under a 96 MiB address-space limit, including late corruption. An
  isolated prior buffered validator succeeds uncapped and fails under that cap.
- Native/shared HTTP suites pass on both backends, as do final checked shared
  exports and existing database/policy/settings regressions. All eight Windows
  x86/x64 linked/CLI disk/embedded variants cross-build; execution remains untested.
- Row/document buffering no longer scales with total batch payload. SQLite work
  sets, collected selection/export graphs and broader snapshot/lifecycle parity
  remain separate resource/consistency work.

## 2026-11-17 Batch board export definition validation

- Validate all board-associated definitions in a native/shared batch instead of
  reconstructing a full response per definition. Shared batches recheck owned
  table bindings and exact source cardinality, preserving quoted identity lookup
  and complete BSON validation; native batches reuse the definition settings
  validator without fetching unused dropdown and board response arrays.
- Check active board administration once when any definition requires it. Stored
  shared `adminOnly` flags must be missing/null or actual booleans: Date/NaN conversion to
  JSON null cannot bypass the gate. Malformed native administrative flags also
  deny export rather than becoming false during integer conversion.
- Normal/checked linked/CLI regressions cover TEXT/JSONB/native sources, late
  corruption/private definitions, settings shadows, ownership/cardinality errors,
  quoted IDs and unrelated boards. Process-count checks prove that adding 130
  definitions adds no per-definition CLI database subprocesses; 130 private
  definitions require only one additional board-admin permission query.
- Expanded live CLI scope exports measured about 2.5–2.9 seconds locally after
  the batches (earlier about 13 seconds; about 3.3 after the previous step).
- Full live shared API/export/clone suites pass on both backends; final checked
  export runs also pass, including Date/NaN flag refusal and source preservation.
- Bounded memory for very large card/definition batches and broader graph
  snapshot/lifecycle parity remain open.

## 2026-11-17 Batch complete board card-source validation

- Read shared board card sources in one database batch, retaining exactly-one
  physical source checks for every projected card. Pin the owned table lookup in
  that statement and use the installed physical identity index for probes.
- Validate every complete typed document in memory, including absent/null fields;
  missing/duplicate sources, corrupt unrelated BSON metadata, malformed field rows
  and failed SQL all deny export. Native TEXT tables need no BSON conversion.
- Normal/checked linked/CLI tests cover TEXT/JSONB, quoted Unicode identities,
  ownership/cardinality failures, numeric identity refusal, late corrupt documents,
  other-board isolation and native fallback. A CLI process-count regression
  proves adding 70 cards adds
  no per-card subprocesses. Existing field-policy regressions also pass.
- Live shared export/clone/rollback suites pass on both backends, with final
  checked shared export runs passing too. The expanded
  CLI scope export measured about 3.3 seconds locally after the value/source
  batches, versus the earlier 13-second measurement; linked remains about 0.07s.
- Per-definition reads, bounded memory for very large source batches and broader
  graph snapshot/lifecycle parity remain open.

## 2026-11-17 Batch board export value authorization

- Check all nonnull assigned board custom-field values in one correlated SQL
  statement, reusing the owned source policy instead of rebuilding it per card
  and spawning a database process for each value. Correlate both card and field
  identities, preserving canonical BSON checks and active board-admin rules.
- Retain full source validation for cards with missing/null fields, definition
  administration checks and storage NULL semantics; JSON conversion does not
  exempt nonnull Date or special-number data from authorization.
- Normal/checked linked/CLI regressions cover later-card orphan refusal, readable
  multi-card values, null orphans and other-board isolation. A CLI process-count
  regression checks that 130 readable assignments add no per-value subprocesses.
- Full live shared HTTP suites pass on linked and CLI SQLite, including export
  identity/history checks, exact source preservation and clone rollback.
- Per-card source reads and per-definition validation remain to be batched;
  broader snapshot/lifecycle and field-policy parity remain open.

## 2026-11-17 Keep typed root references inside selection scope

- Validate exact canonical board and explicit root identities before any selection
  action. Reject mixed invalid roots instead of allowing edit/save parameters to
  bypass filtering, and preserve case-distinct IDs during collection/deduplication.
- Require BSON string identity for root board/lane/list/card/checklist links used
  in expansion and collection, including nested attachment metadata and history.
  Pair each OR branch with its own type check, retaining valid alternative links
  and optional board fields on card/checklist-owned rows.
- Cache owned root descriptors per graph, validate declared column mappings and
  agree with projected values. Pin model/version/collection settings and view SQL
  in queries and clone/export guards; ambiguous IDs and stale bindings deny use.
  Physical ID probes use the installed index rather than repeated table scans.
- Normal/checked linked/CLI tests cover typed fields, nested paths, descriptor/view
  changes and indexed lookup. Live tests cover lookalikes, valid OR alternatives,
  exact-case selections, mixed edit/save refusal and source/file preservation.
  Native/shared HTTP and eight Windows cross-builds pass; Windows execution is
  still unverified.
- The expanded CLI export fixture took about 13 seconds locally because board-wide
  permission checks issue per-card subprocess queries. Its test keeps all data and
  assertions with a 30-second export timeout; policy batching remains open, along
  with embedded-relation identities and broader graph/lifecycle parity.

## 2026-11-17 Respect BSON reference identity in shared checks and cascades

- Declared root foreign keys now require actual nonempty BSON string references
  and string parent IDs, validating matching parent source metadata. ObjectId or
  Regex lookalikes cannot acquire authority from a plain text SQL projection;
  nullable/missing references remain optional.
- Explicit reference writes establish BSON string metadata, including same-text
  repairs of old Regex fields. Null clearing and unrelated typed source data are
  preserved; source-based inserts without a canonical reference are rejected.
- Delete cascades follow only canonical string owner/child relationships and
  preserve unsupported lookalikes unchanged. Generate cascade predicates after
  all physical root names are known and restore custom triggers after owned ones,
  retaining their prior delete ordering through adapter reinstall.
- Normal/checked SQL tests cover 48 mixed TEXT/JSONB reference cases, explicit
  repairs, invalid-write rollback and typed cascade isolation. Live Mongo/SQL
  tests verify parent/child identity, source preservation and custom delete order
  on both backends. Native/shared HTTP and eight Windows cross-builds also pass;
  Windows execution is unverified. Other scopes and lifecycle work stay open.

## 2026-11-17 Preserve mapped root-field presence during selection clones

- Build explicit shared-root clone patches containing only intentional ID, title,
  timestamp, ordering/counter and canonical reference changes. Untouched mapped
  fields retain original BSON types, bits, nulls and absence, including required
  fields missing in an existing source and nested parent objects.
- Carry the partial patch in an insert-only source envelope through existing root
  views, retaining their reference/unique checks. Ordinary inserts keep their
  initialization/default behavior, and selection download formats stay unchanged.
- Require a canonical string source ID and distinct string destination ID; reject
  malformed envelopes, unknown patch columns and invalid identities. Nonstring
  reference lookalikes retain their original data identity. Shared descendant
  traversal accepts only BSON string parent links, and failed ID queries deny
  graph collection instead of silently narrowing the selection.
- Normal/checked and real SQL tests cover presence/type/identity and TEXT/JSONB
  behavior. Live both-backend lane clones cover all seven root models, nested
  settings, remapped references and preserved attachment bytes. Native HTTP,
  root interoperability and eight Windows cross-builds pass; Windows execution
  remains unverified. Legacy forms, other typed scopes and lifecycle parity stay open.

## 2026-11-17 Retain typed managed card relations during selection clones

- Capture complete typed card source privately alongside the root seed. Audit
  copied relation metadata as well as projected values before preparing files.
- Copy shared members, assignees, labels, custom-field values and dependencies in
  a final typed transaction stage. Preserve stored BSON types, row extras, order
  and missing/null/empty states instead of recreating values from today's field
  definition. Native relation insertion keeps its existing behavior.
- Remap selected dependency targets, including forward/back/self references;
  retain external targets and opaque nested data. Validate canonical string keys,
  destination identity/board binding and duplicate logical relation keys.
- Recheck source/permission and destination-card guards before and after typed
  relation writes. Failed validation, stale bindings and trigger-injected protected
  values roll back records/activities and prepared attachment files.
- Normal/checked kernel and live both-backend tests cover typed values, metadata,
  presence, remapping, duplicate/type refusal and permission rollback. SQL extension
  tests verify TEXT/JSONB and failed-transaction preservation; native HTTP and eight
  Windows cross-builds cover existing behavior (Windows execution is unverified).
  Mapped root field presence, other legacy forms and lifecycle parity remain open.

## 2026-11-17 Check typed BSON identity during selection exports

- Capture complete typed source beside shared root projections in the same SQLite
  read snapshot. Audit board/card/definition/history and other selected root data
  using BSON metadata, so Regex/ObjectId/Date lookalikes cannot acquire string
  identifier authority through a plain SQL JSON rendering.
- Preserve literal nonstring activity markers and metadata-like string keys.
  Audit native and relation rows with the existing payload checks, and recheck
  captured root model/collection bindings before delivery. Missing ownership denies
  collection without a downloadable payload.
- Keep audit sources and binding checks private: downloaded selection JSON retains
  its existing keys and null source columns, and source BSON remains unchanged.
- Live tests cover typed field/board identifiers in nested card data, activities
  and selected definitions, literal Regex markers, ownership refusal and exact
  source preservation in normal and checked builds on both backends. Native/shared
  HTTP and eight Windows cross-builds cover existing behavior; Windows execution
  remains unverified. Broader clone/import/query and lifecycle work remains open.

## 2026-11-17 Retain unknown BSON subtrees in cloned root records

- Capture typed root seeds alongside projected columns in the same SQLite read
  snapshot. Validate owned root model/collection bindings and pin the descriptor,
  version and collection settings through clone preflight and transaction guards.
- Remove managed relations from seeds so existing clone remapping reconstructs
  them once. Insert overlays retain unchanged unknown Date, Long, Binary subtype,
  ObjectId, Timestamp, Regex and special-double metadata, bits and subtree order.
- Validate plain JSON columns without inferring BSON integer widths, allowing
  unsigned timestamps to be inspected. Decode SQL serialization boundaries once;
  metadata-like string keys inside source data remain ordinary literal values.
  Typed seed checks distinguish BSON identifiers from string lookalikes; existing
  card field rows also require canonical string IDs before API/clone access.
- Fail selection collection on SQL/ownership/source errors instead of silently
  treating an error as an empty selection. Later model/collection changes roll
  back cloned records and metadata through existing transaction/file cleanup.
- Normal/checked seed and payload tests cover metadata retention, managed-array
  exclusion, insert overlays, invalid paths/source, unsigned JSON and literal keys.
  Live shared HTML clones compare stored opaque BSON byte-for-byte, including
  types/bits/order; native/shared HTTP and Windows checks cover existing behavior.
- The current FerretDB source oracle passes with installed Go 1.27.3 using only a
  temporary probe-module directive override; its declared Go 1.27.4 toolchain is
  unavailable. Maintained source files are unchanged.
- Exact managed-relation metadata/presence, mapped-field presence and other clone
  lifecycle details remain open, alongside import and generic query permissions.

## 2026-11-17 Enforce custom-field permissions during selection clones

- Check only rows actually copied by a clone, including recognized fields inside
  their JSON/source payloads. Nonnull hidden/read-only values require active
  board administration; site-admin status alone is insufficient. Assigned nulls
  remain copyable, and unrelated history that is not copied does not block cloning.
- Collect current payload/board/source-card guards before preparing files, execute
  them inside the write transaction and repeat them before commit. Check every
  destination card's actual nonnull custom values, including values introduced
  by a trigger after an assigned null was copied.
- Roll back copied rows, activities, policy changes and prepared attachment files
  on failed guards. Preserve existing deep-clone remapping and file failure cleanup.
- Both-backend native/shared HTML tests cover normal/protected/null/admin cases,
  revocation, injected destination values and unchanged originals. Checked/normal
  helper tests exercise correlated card guards and collected payload SQL checks.
  The committed clone copies a read-only value for an ordinary editor under the
  new regression. All eight Windows cross-build variants pass.
- Exact unknown BSON/type/presence cloning, import permissions, generic HTML/query
  surfaces and the remaining definition/automatic-card lifecycle stay in TODO.md.

## 2026-11-17 Check activity and embedded field payloads in selection exports

- Inspect exported payloads recursively before delivery, including activity old/new
  values, customFieldValue aliases, nested custom-field arrays and integrity hashes.
  Decode JSON columns and validate typed source seeds where provided; refuse
  unreadable values, malformed encodings and non-admin hash exports.
- Resolve historical field visibility by board/definition without requiring a live
  card. Board admins retain readable history; site-admin status alone does not
  grant access to protected values or hashes. Preserve null/missing semantics.
- Inspect without rewriting payloads or source rows. Unknown Date/Long/Binary
  data and readable JSON remain unchanged, while denied responses contain no
  graph or attachment headers. Existing board-wide and captured-row gates remain.
- Normal/checked tests cover 156 direct/nested/JSON/BSON payload cases on both SQL
  backends, including invalid input, aliases, hashes, case-sensitive IDs and
  historical access. Native/shared HTML tests cover orphan activity data,
  readable history, hash administration and nested card extras without mutation.
  The committed exporter exposes orphan activity values under the new test; all
  eight Windows linked/CLI disk/embedded cross-build variants pass.
- Clone/import, generic HTML/query surfaces and other value-bearing paths remain
  in TODO.md. This step covers selection export payloads, not every field surface.

## 2026-11-17 Gate selection exports on board-wide field visibility

- Check every board card and associated definition before collecting a selection
  export, following the source's board-wide export gate. A narrower selection
  cannot bypass private values or unassigned admin-only definitions elsewhere.
- Require active board administration for boards with admin-only definitions;
  site administration alone does not bypass the gate. Unknown/wrong-board
  nonnull custom values block exports even for admins. Null/missing orphan values
  and readable read-only fields retain the source export behavior.
- Validate shared typed source metadata and fail closed on missing/error policy
  queries. Recheck board policy before response delivery and check captured
  nonnull value rows too, including rows cleared after graph collection.
- Native/shared HTML HTTP tests cover narrowed selections, private/orphan values,
  global/admin boundaries, readable read-only fields and nulls. Normal/checked
  tests cover board-wide checks and captured-row refusal on both SQL backends.
  The committed selection handler fails the new export gate regression; all
  eight Windows linked/CLI disk/embedded cross-build variants pass.
- Activity payloads and other embedded/unknown export data still require their
  own policy reconciliation. Clone/import and other value-bearing paths remain
  open in TODO.md; this step does not establish full export/field-policy parity.

## 2026-11-17 Validate and authorize definition permission flags

- Accept readOnly/adminOnly on definition creation through canonical JSON, form
  fields and lowercase aliases. Validate their boolean values and reject invalid
  or conflicting aliases before mutation; store native integers/shared BSON
  booleans and return them through definition GET.
- Follow model creation permissions: ordinary board writers may create read-only
  fields, while admin-only fields require active administration of the board.
  Site administration alone does not grant that protected-field permission.
- Reuse typed board/user policy checks inside the creation transaction before
  writes and after the activity. Check the resulting definition and exact board
  association before commit; revoked roles, disabled users, changed bindings,
  foreign-board additions and malformed permission flags roll back every write.
- Both-backend native/shared HTTP tests cover input aliases, stored flags, editor
  and global-admin boundaries and post-activity revocation rollback. Normal/checked
  policy tests cover creation gates and exact board associations; the committed
  API baseline silently discards requested flags. Windows cross-build checks pass.
- HTML, selection clone/export, activity and query policy boundaries, definition
  edit/delete, dropdown creation and automatic-card behavior remain in TODO.md.

## 2026-11-17 Enforce custom-field value policies at the API boundary

- Mask unreadable values as null on every API card response while preserving field
  IDs, array positions and absent values. Missing definitions and definitions not
  linked to the card board are unreadable, including for administrators.
- Require active board administration to read adminOnly values or write adminOnly
  and readOnly fields. Ordinary readOnly values remain readable. Site-admin status
  alone does not grant protected-field access; ordinary board access is also checked.
- Evaluate the current field, card, board and user inside the write transaction,
  both before mutation and before commit. Revoked membership, disabled users,
  changed definitions/associations, moved cards and changed adapter bindings cause
  rollback of the value and triggered changes.
- Resolve shared sources through owned metadata, validate complete typed documents
  and require actual BSON string identifiers/boolean policy flags. Ambiguous,
  missing, malformed or incompatible policy data fails closed without returning
  unmasked values. Batch read checks in groups of 64.
- Native/shared HTTP regressions on both backends cover all card response routes,
  role changes, global-admin boundaries, missing definitions, malformed BSON and
  post-write policy revocation. Normal/checked helper tests cover 132-field batches,
  Unicode/quoted IDs and query-error masking; live shared tests cover 70-field
  batches and corrupt metadata. The committed API baseline exposes missing/wrong-
  board definition values under the new regression. Eight Windows cross-build
  variants pass.
- Definition permission-flag input controls and HTML, selection clone/export,
  activity, query and other value-bearing policy paths remain open in TODO.md.

## 2026-11-17 Store custom-field permission flags for policy enforcement

- Add native readOnly/adminOnly boolean columns with false defaults and boolean
  constraints. Upgrade older native stores before caching tenant handles, keeping
  existing rows, related data and previously stored flags intact.
- Validate existing column shape and values before adding either missing column;
  refuse incompatible columns, views and foreign source stores. Accept concurrent
  successful upgrades without rebuilding the definition table.
- Map shared flags as BSON booleans and include native flags in definition reads.
  Regression tests cover preserved true flags, defaults, incompatible data, live
  Mongo/SQL edits, exact unrelated BSON preservation and older adapter upgrades.
- Normal/checked definition tests and both-backend native upgrade/live SQL/shared
  HTTP suites pass, as do both native HTTP suites. All eight Windows x86/x64 linked/CLI disk/embedded
  cross-build variants pass; the committed baseline fails the new policy fixture.
- This supplies storage and metadata only. Value visibility/write enforcement,
  definition input controls and HTML/export/clone/activity policy parity remain
  unfinished in TODO.md.

## 2026-11-17 Map scalar custom-field settings through the definition API

- Parse settings objects or form JSON, persist currency/template properties through
  their canonical columns and retain other JSON settings in the protected remainder.
  Definition creation keeps settings, board association and activity transactional.
- Validate known string types, Jira enums/field IDs, strict recursive JSON and the
  schema's JavaScript UTF-16 length limit. Reject invalid input before mutation.
- Return supported native metadata with reconstructed settings and shared source
  documents with BSON Date JSON conversion, flags, board IDs and timestamps.
- Normal/checked validation tests and native/shared HTTP suites verify JSON/form
  round trips, empty strings, Unicode limits, metadata reads and failure rollback.
  The old committed API silently discards a supplied currency setting; all eight
  Windows x86/x64 linked/CLI disk/embedded cross-build variants pass.
- Dropdown-array creation remains a separate presence/managed-relation step and
  is refused rather than silently discarded. Definition edit/delete, field-policy
  parity, automatic-card policies, typed migration and clone/export remain in TODO.

## 2026-11-17 Store unmapped custom-field settings without shadowing columns

- Add settings_json as a JSON-object remainder for settings beyond currency,
  template fields and dropdown items. Generate explicit protected child names and
  support scoped remainder projection/writes while retaining existing root remainders.
  New shared definitions receive the object default without replacing seeded settings.
- Preserve mapped settings/dropdowns and unchanged typed BSON when round-tripping
  the remainder. Reject malformed objects, protected child keys and incompatible
  parents; multi-row failures leave source data unchanged.
- Add a transactional native column upgrade before handle caching, preserving
  existing rows/relations and accepting concurrent successful upgrades. Validate
  existing column shape/data and refuse conflicts, views and foreign source stores.
- Both-backend upgrade tests cover fresh/old stores, concurrent openers, JSON checks
  and refusal without mutation. Live SQL tests cover typed remainder round trips
  and upgrades from older views/descriptors lacking the column; HTTP suites pass.
  All eight Windows x86/x64 linked/CLI disk/embedded cross-build variants pass.
- Full settings API mapping/validation, legacy-root normalization, typed migration
  and remaining definition/clone/export lifecycle work stay open in TODO.

## 2026-11-17 Map custom-field SQL settings to their nested source paths

- Generate currencyCode, stringtemplateFormat and stringtemplateSeparator columns
  from settings.currencyCode/settings.stringtemplateFormat/settings.stringtemplateSeparator,
  matching the maintained model instead of reading/writing unrelated root fields.
- Verify live two-way SQL/Mongo edits, new SQL definitions, missing settings objects,
  dropdown coexistence and exact preservation of unknown Date/Long/Binary metadata.
  Refuse incompatible scalar settings parents with full multi-row rollback.
- Reinstall corrected views/descriptors over the old flat projection without
  changing source documents or legacy root properties. The old committed mapping
  reproduces wrong root-value reads rather than the canonical settings values.
  Shared HTTP checks and all eight Windows x86/x64 cross-build variants pass.
- Full settings API payloads/storage, legacy-root normalization policy, definition
  lifecycle, typed migration and clone/export remain in TODO; native schema columns
  and the wider interoperability/platform gates are unchanged.

## 2026-11-17 Make custom-field definition creation atomic

- Commit the definition, board association and authenticated createCustomField
  activity in one transaction. Roll back all three on storage failure and return
  an error rather than a successful ID for partially created data.
- Validate non-empty string names, the eight supported types and Boolean options.
  Support canonical camel-case options and legacy lowercase spellings, reject
  conflicting aliases/duplicate inputs, and retain the default text type.
- Return _id/name/type from the definition-list endpoint, matching the maintained
  API rather than renaming the field name to title and omitting its type.
- Native/shared HTTP tests cover every type, canonical/legacy/form flags, malformed
  bodies, authenticated activity attribution and injected AFTER-write failure at
  each transaction stage. Against committed old code, a failed board link returns
  HTTP 200 and leaves changed data. All eight Windows x86/x64 cross-build variants
  pass. Source-side definition settings and remaining lifecycle
  operations stay open in TODO alongside typed migration and clone/export.

## 2026-11-17 Type first edits of assigned custom-field values

- Match WeKan's actual assignment paths, which initialize custom fields with null.
  Use the live definition when SQL first edits an assigned null/missing value,
  rather than turning numbers, checkboxes, dates and multi-select arrays into text.
- Read definition counts/types inside the statement. Reject unsupported or ambiguous
  definitions; preserve the established text fallback for untyped legacy rows with
  no definition. Already typed values retain their stored BSON-type policy.
- Apply Date schema hints to the selected existing row, preserving sibling/root
  metadata and freeing the previous schema snapshot before rebuilding the hint.
- Add live SQL tests for all eight supported definition types in null/missing states,
  exact BSON, invalid-value refusal, definition changes and multi-row rollback.
  Shared HTTP regressions now start typed fields in assigned-null state and verify
  both database backends, typed responses and unchanged unknown BSON properties.
  Against the previous commit, a first multi-select edit becomes text. All eight
  Windows x86/x64 linked/CLI disk/embedded cross-build variants pass.
- Explicit type changes, normalized typed migration/validation, clone/export and
  the broader interoperability/platform gates remain in TODO.

## 2026-11-17 Decode API route identifiers once before scope checks

- Decode the pinned FPC router's raw captured identifiers before API tenant,
  authentication and resource-parent handling. Preserve path plus signs and
  decode encoded slash/percent characters inside the captured ID without routing
  the path again.
- Validate percent escapes, UTF-8 and control bytes. Stage all parameters before
  committing them, then mark trusted request-local completion to prevent a second
  decoding pass; query fields cannot supply that marker.
- Normal/checked tests cover every API parameter, malformed input, atomic failure,
  plus preservation and idempotence. Native/shared HTTP tests cover encoded Unicode,
  spaces, plus/percent/slash IDs, user/member/assignee routes and foreign-parent
  denial without mutation. Restore Unicode quoted IDs in custom-value regressions.
  The old committed entry point reproduces the Unicode-ID 404; all eight Windows
  x86/x64 linked/CLI disk/embedded cross-build variants pass.
- Keep normalized typed migration/validation, explicit type changes and selection
  clone/export in TODO, along with the broader platform/interoperability gates.

## 2026-11-17 Return typed shared custom-field JSON values

- Read shared card values through matching owned-model/collection metadata and
  validate their complete SJSON before producing a response. Preserve numbers,
  booleans, string arrays, nulls and missing values; keep literal text literal.
- Render BSON Date values as UTC JSON Date strings, including year zero, signed
  extended years and TimeClip boundaries. Match JSON.stringify for invalid dates,
  non-finite doubles and negative zero without platform calendar dependencies.
- Omit root/row-private fields and BSON schema metadata. Refuse corrupt typed data
  with one complete HTTP error, leaving stored BSON unchanged. Native normalized
  stores retain their existing TEXT response contract.
- Normal/checked kernels pass 177 independent Node Date vectors. Shared HTTP tests
  on both backends cover live typed values, full-range dates, read-only behavior,
  missing/null values and corrupt metadata; native HTTP tests retain text output.
  Against committed old code, the HTTP regression receives a string for an array.
  All eight Windows x86/x64 linked/CLI disk/embedded cross-build variants pass.
- Normalized typed migration/validation, explicit type changes, percent-encoded
  route IDs and selection clone/export remain in TODO.

## 2026-11-17 Make custom-field API replacement atomic and truthful

- Replace unchecked INSERT OR REPLACE with one transactional UPDATE followed by
  insertion only when the row is absent. Existing embedded row properties and
  BSON type metadata survive replacements; failed writes roll back and return
  an error rather than a false success.
- Parse JSON scalars and string arrays explicitly, retain form/JSON string input,
  and reject missing/duplicate values, objects, nulls, non-string array elements,
  NUL characters and non-finite JSON numbers before SQL mutation.
- Serialize successful card IDs with the JSON writer, including quoted IDs.
  Native/shared HTTP tests cover repeated writes, empty values, JSON/form arrays,
  numbers, booleans, dates, Unicode text, scope guards and rollback after an
  injected AFTER-write failure on both SQLite backends. Against committed old
  code, a replacement returns HTTP 200 while Mongo still contains the old value.
- Typed API response values, explicit field-type changes, normalized-store typed
  migration, percent-encoded route IDs and clone/export compatibility remain open.

## 2026-11-17 Insert shared custom values by field definition

- Read the current custom-field definition inside each shared SQL insertion.
  Convert text, number/currency, checkbox, date, dropdown/multi-select and
  stringtemplate values to their corresponding BSON types.
- Supply an explicit Date schema hint for appended date values while retaining
  existing sibling/root BSON metadata. Refuse missing/ambiguous/unsupported
  definitions and invalid input rather than silently storing text.
- Add real FerretDB tests for every supported type, live definition changes,
  missing/empty source arrays, duplicate refusal, exact BSON and multi-row rollback
  on both SQLite backends. The regression fails against the previous committed
  code because a numeric value is stored as text.
- Explicit type changes, typed API input/output, normalized migration and selection
  clone/export remain in TODO; the broader interoperability milestone stays open.

## 2026-11-17 Preserve existing shared custom-field value types

- Use the stored BSON schema when SQL updates an existing custom-field value.
  Preserve numeric/boolean/Date/string-array values rather than turning them into
  text; keep text literal and unknown fields/siblings intact.
- Accept finite numeric input, checkbox values, integer/ISO dates and strict JSON
  string-array text. Refuse invalid values and unsupported BSON replacement;
  preserve unchanged values and statement-level rollback.
- Add real FerretDB/SQL regression cases for both database backends, exact BSON,
  integers above 2^53, pre-epoch dates, Unicode/escaped arrays, no-op updates and
  multi-row rollback. The new test reproduces type loss with committed old code.
- New typed insertion/type-change and API/clone/export contracts remain in TODO;
  this step does not close the broader interoperability milestone.

## 2026-11-17 Render native deletion confirmation details

- Replace the English generic confirmation count with native Confirm/Delete selected,
  Details and Cancel captions plus per-kind selected/affected data counts. Count
  card cascades and explicit same-board inbound dependencies; omit retained board
  labels/custom-field definitions from the deletion list.
- Dispatch fixed action_confirm-delete independently of captions, preserving legacy
  confirmation, scoped permission checks and transactional deletion. Preview errors
  retain the existing viewer frame without performing deletion.
- Installed-locale HTTP and linked/CLI no-JS/no-cookie Chromium checks pass for
  descendant cards, related rows, legacy duplicated comment metadata, inbound links,
  retained definitions/foreign-card links, attachment bytes and cancel/confirm flows.
  A valid-session probe precedes replay against an intact sibling, proving consumed
  proof refusal without relying on missing IDs or incorrect client binding.
- Existing complete HTTP/browser suites and native parser checks pass. Validation/
  error prose, enrollment instructions, remaining locale data and broader RTL/platform
  acceptance remain open in TODO.

## 2026-11-17 Advertise single-request HTTP connection closure

- Reproduce HTTP/1.1 responses without Connection: close while the pinned FPC
  server frees each socket after one request, causing immediate pooled requests
  to fail with connection resets.
- Set the close policy in common response initialization on every target. Retain
  Unix connection tracking/signal handling and the default server on other targets.
- Verify both database backends with mixed HTML/static/JSON/error/redirect statuses,
  wire EOF, reusable Python clients and rapid pooled Node GET/POST requests.
  Shutdown/restart/integrity tests and all eight Windows build variants pass.
- Recheck committed source plus only this transport patch in an isolated snapshot,
  independently of pending confirmation UI changes. Windows/retro runtime behavior
  and other unfinished platform acceptance remain open in TODO.

## 2026-11-17 Translate selection edit fields and native Save

- Reuse native edit/selection, item-kind, title/color/description and Save keys
  under the same resolved viewer locale as the edit frame. Retain stable submitted
  field names and escaped original user values.
- Add label associations on supporting browsers, with safe deterministic textarea
  targets independent of Unicode/punctuation object IDs. Avoid including textarea
  user content in its accessible label. Show a code-only color example; the shared
  color component keeps its existing hint by default for other callers.
- Dispatch fixed action_save independently of captions, retaining legacy Save and
  selection/proof guards. Both-backend parser/color checks and linked/CLI installed-
  locale HTTP/no-JS/no-cookie Chromium pass, including UTF-8 ID/content save round
  trips, scoped fields, invalid saves and foreign/ambiguous command refusal.
- Confirmation explanations, validation/error prose, other application text and
  remaining locale/RTL/platform acceptance stay open in TODO.

## 2026-11-17 Translate native selection toolbar actions

- Reuse existing native Edit/Delete selected/Unselect all/Export selected/Copy
  selection captions and Multi-Selection/swimlane/list/card summary labels. Pass
  the resolved board locale into the toolbar, including header/profile selection.
- Submit fixed action_edit/delete/clear/export/clone names independently of their
  captions. Normalize before authorization/proof admission and reject duplicate,
  unknown, multiple, arrow-mixed or legacy-mixed native commands. Legacy action
  forms and non-consuming export semantics remain compatible.
- Both-backend parser/markup checks, installed-locale guest/admin HTTP captions
  and no-JS/no-cookie Chromium native labels/actions pass. Foreign selections and
  ambiguous commands retain data/proofs; native export retains JSON and proof reuse.
- Selection edit/confirmation prose, enrollment instructions, other application
  messages and remaining language/RTL/platform acceptance stay open in TODO.

## 2026-11-17 Keep empty swimlane viewport positions reachable

- Reproduce an empty lane retaining X 999 with no vertical escape. Clamp its
  column to X 1, keep vertical neighbors independent of horizontal list count,
  and normalize a board with no swimlanes to X 1 / Y 1.
- Render an empty lane's map placeholder as a clickable, current-position-colored
  cell with a native no-items description, preserving session/locale URLs.
- Linked/CLI HTTP and no-JS/no-cookie Chromium verify middle/last empty lanes,
  up/down/map round trips, LTR/RTL locale continuity, coordinate bounds, current
  color and unchanged board content. Existing movement and widget suites pass.
- Record this completed minimap behavior in TODO; broader responsive/retro and
  remaining localization/platform work remain open.

## 2026-11-17 Translate viewport captions and minimap legend

- Reuse native View/Board/color/current/cards/no-items keys for physical viewport
  captions, map description and legend. Keep arrow captions in an isolated LTR
  run; logical coordinates and physical RTL neighbor mapping remain unchanged.
- Add stable map/direction data attributes so behavior does not depend on English
  descriptions. Extend installed-locale HTTP checks to descriptions/legend/arrows
  and browser checks to native captions and real Finnish/Arabic/Hebrew navigation.
- Linked/CLI HTTP and no-JS/no-cookie Chromium suites pass, including existing
  movement, published widget, map and progressive drag workflows.
- Action-button/selection captions, other application prose, remaining language
  assets and broader responsive/retro acceptance remain open in TODO.

## 2026-11-17 Decouple native movement arrows from submitted captions

- Render fixed move_up/down/left/right submit names with ASCII arrow captions,
  keeping input/table direction isolated and the physical keypad order intact.
  Direction no longer depends on visible English words; HTML3.2 inputs remain usable.
- Normalize one native arrow before selection/proof admission. Reject duplicate,
  unknown, multiple or legacy-mixed commands without data changes or proof
  consumption. Existing legacy direction/drop/action clients retain their behavior.
- Both-backend parser/markup checks pass. Linked/CLI real HTTP and no-JS/no-cookie
  Chromium cover native RTL moves, caption-independent dispatch, rejected-command
  rollback/proof reuse, published widget direction and progressive drag workflows.
- Action-button/selection captions and minimap explanations remain untranslated
  work in TODO; document the new input protocol and legacy compatibility.

## 2026-11-17 Translate board navigation and empty/not-found states

- Reuse existing native board/title, all-boards/view-all and empty-item strings
  in direct and published board rendering. Pass the resolved direct viewer locale
  into the body so header-only selection matches its frame.
- Translate inaccessible/missing board responses and published unavailable-board
  text while retaining 404/access checks and escaping user-controlled titles.
- Reproduce English output under an Acehnese frame; verify installed locale
  captions plus query/profile/header selection, no-lane/list/card states and
  private-board denial. Linked/CLI HTTP and no-JS/no-cookie Chromium navigation,
  empty-state and translated 404 checks pass with existing movement workflows.
- Movement/action captions, minimap explanations and other application text remain
  separate unfinished localization steps; submitted command values are unchanged.

## 2026-11-17 Share resolved page locale with published widgets

- Reproduce a Finnish published frame with an English board-list heading when
  language comes only from Accept-Language. Pass the resolved page locale into
  widget rendering through a transient copy of the validated session.
- Keep native view captions, board/state links and signed widget hidden fields
  consistent with the frame for header/profile/query selection. Preserve user
  preferences, session identity, access checks and independent saved page direction.
- Add HTTP and no-JS/no-cookie Chromium checks for guest/member/admin views,
  private boards, invalid sessions, query overrides, fixed LTR/RTL pages, fragments
  and signed action context. Existing full linked/CLI HTTP/browser suites pass.
- Other page/message translations, missing assets and remaining RTL/platform
  acceptance continue in TODO.

## 2026-11-17 Translate native home-page captions

- Resolve the viewer language before rendering the home body. Reuse existing
  board/empty-state, account/admin and sign-in/register translations, escaping
  all captions and retaining board title text and access checks.
- Reproduce the English-only body under an Acehnese frame, then verify every
  installed locale on guest/member home views. Check profile/query/header
  precedence, administrator isolation, invalid/client-mismatched sessions,
  private-board refusal, escaped titles and absence of request-state leakage.
- Linked/CLI HTTP suites and no-JS/no-cookie Chromium home/navigation checks pass.
  OTP/enrollment HTTP/browser flows retain account identity; update stale browser
  assertions to select the login form and retain its validated locale URL.
- Home captions are complete for installed assets; other application messages,
  enrollment instructions, language assets and RTL/retro acceptance remain open.

## 2026-11-17 Verify ARM hard-float cross-builds and record runtime limits

- Build a separate ARMHF compiler and matching EABIHF/VFPV3 runtime units. Reproduce
  the incorrect ARMEL loader from an ARMEL compiler with application ABI flags;
  a clean compiler build with FPC_ARMHF selects the correct hard-float loader.
- Add four current armhf/armv7 disk/embedded CLI compile checks with ELF32/ARM/
  EABI5/loader validation and a compile-time hard-float libc/libm ABI probe.
- Record the pinned compiler's known soft-float ELF metadata (FPC 40374). Runtime
  ABI and embedded HTTP attempts fail inside QEMU's target loader on the 16 KiB-page
  host, matching Debian 1114725; page-size override does not help. No ARM runtime
  acceptance is claimed. Keep those checks and other platform work open in TODO.

## 2026-11-17 Verify current Windows x86 cross-builds

- Build a separate pinned Windows i386 compiler/runtime prefix and compile the
  current disk/embedded linked/CLI servers as PE32 console executables.
- Generalize the Windows regression to independent x86/amd64 prefixes and parse
  actual PE import directories through section headers. Require the correct
  machine/format, kernel32 import and linked-only sqlite3.dll dependency.
- All eight variants pass. Update reproduction docs and remaining TODO; Windows
  runtime, entropy, DLL/resource and shutdown acceptance remain unverified.

## 2026-11-17 Fix Windows embedded resource compilation

- Reproduce the current Windows amd64 embedded build failure: RT_RCDATA is not
  declared by Classes on Windows. Conditionally import Windows in the generated
  resource unit for public assets and private SQL lookup.
- Add a four-variant Windows build regression and verify MZ/PE signatures, AMD64
  architecture, PE32+ console format and linked SQLite DLL reference. Disk and
  embedded linked/CLI builds all pass with the pinned aarch64-hosted compiler.
- Native exact-byte/private-seed resource checks and all four Linux amd64 builds
  also pass. Record current verification separately from the historical matrix;
  Windows runtime, DLL/entropy/shutdown and other platform acceptance remain open.

## 2026-11-17 Verify linked amd64 SQLite runtime

- Add optional linked SQLite coverage to the isolated amd64 cross-build check;
  disk/embedded CLI and linked variants all produce verified x86-64 executables.
- Run the directory-free embedded linked server under QEMU with verified Debian
  amd64 SQLite 3.46.1 libraries. The application and database engine execute as
  target code; bootstrap/refusal, registration, Designer, locale/resource bytes,
  translated/RTL pages, SQL privacy and clean shutdown all pass.
- Document target-only library paths and package versions. Physical hardware,
  foreign CLI deployment and other operating systems remain open in TODO.

## 2026-11-17 Verify emulated amd64 embedded HTTP runtime

- Add optional argument-safe executable runner and backend selection to the
  copied-executable embedded HTTP suite, retaining native linked/CLI defaults.
- Run the x86-64 embedded CLI server under private QEMU with target libc/libgcc.
  Admin/tenant/Designer bootstrap, missing override refusal, exact resource bytes,
  translated auth/RTL page, private SQL URLs and clean shutdown pass. Native
  linked and CLI suites also pass with the optional runner unset.
- Record that SQLite child processes are native host commands; target-native
  SQLite, linked amd64 SQLite, physical hardware and other platforms remain open.

## 2026-11-17 Verify current Linux amd64 cross-builds

- Build isolated x86-64 GNU binutils, FPC compiler/units and a verified Debian
  target libc sysroot without modifying host libraries. Resolve aarch64-host
  80-bit constant compilation and absolute target linker-script paths.
- Compile the current disk and full embedded CLI servers and verify executable
  ELF64/little-endian/x86-64 headers. Add a reproducible temporary build check;
  both variants pass, including generated public/locale/private SQL resources.
- Document exact compiler revision and build flags. Distinguish the historical
  June matrix from current verification; foreign runtime and other targets remain open.

## 2026-11-17 Embed private database bootstrap SQL

- Bundle tenant/Designer SQL separately from the public asset URL index and register
  a private seed lookup. Fresh embedded binaries no longer require schema files or
  source directories to initialize administrators, tenants and Designer tables.
- Add bounded SQL selection with explicit file precedence, embedded defaults and
  ordered disk candidates. Reject missing/empty/NUL/oversize overrides and invalid
  callbacks without silent fallback; accept UTF-8/BOM input. Disk Designer lookup
  also supports its SQL file beside the executable.
- Reproduce missing-schema initialization failure, then build linked/CLI executables
  and copy only each executable into an empty run directory. Verify admin/registration/
  Designer/page workflows, exact static/catalog/locale bytes, translated forms,
  non-public SQL URLs, explicit missing-file refusal and clean shutdown.
- Private selection, UTF-8 override, SQL-only bundle and full resource checks pass;
  both disk-mode HTTP suites retain compatibility. Update deployment docs/TODO;
  supported cross-target builds and runtime acceptance remain open.

## 2026-11-17 Skip missing aliases in embedded assets

- Skip dangling aliases and non-files when indexing embedded asset trees, matching
  disk availability while retaining valid file aliases. Reproduce the previous
  full resource build failure on missing regional locale links.
- Add a native resource/lookup regression for exact UTF-8, binary and valid-alias
  bytes with no disk asset fallback, and compile the full current public/i18n bundle.
  Require every installed catalog file in the index; all checks pass.
- Fresh directory-free HTTP/schema bootstrap and cross-target acceptance remain
  separate unfinished steps in the embedded-build checklist.

## 2026-11-17 Add Bosnian language asset

- Add the missing portable Bosnian asset in local English key order, retaining
  2,089 maintained source values. Fill the English byte unit and nine compatibility
  phrases using existing native terminology, plus two literal title templates.
- Register the native Bosanski identity: 154 language identities are installed and
  91 source entries still need assets. Add native vocabulary/legacy/unit/order and
  exact argument-inventory regressions.
- Catalog, token audit, all-identity negotiation and UTF-8 readers pass. All installed
  authentication forms pass linked/CLI HTTP checks; final byte-unit and reader checks
  also pass. The overall contextual token audit remains at 1,143 differences.

## 2026-11-17 Repair Traditional Chinese attachment activity

- Restore canonical attachment/card/list/board arguments in Hong Kong, Traditional
  and Taiwan attachment-deletion templates, using each locale's existing native
  noun labels as the reference. Replace their English swimlane fragment with the
  existing Chinese term, retaining all correct Chinese prose and other values/order.
- Record the three keys and add native-vocabulary/wrong-language-fragment regressions
  alongside exact English argument inventories. Token, French and
  installed-language UTF-8 reader checks pass.
- The audit now leaves 1,143 contextual differences. Other language quality/assets
  and untranslated application text remain open.

## 2026-11-17 Repair contextual French argument templates

- Close the French custom-field value argument and repair two stale search-code
  examples to the English source's literal `user:` and `has:-due` syntax. Compare
  against the previous commit: exactly three reviewed code-span substitutions,
  with all surrounding French prose, other values and key order unchanged.
- Record repaired keys and verify every base French argument inventory in addition
  to regional French checks. Token, Acehnese/Bulgarian and all-language UTF-8 reader
  regressions pass; no translation service is used.
- The overall audit leaves 1,146 contextual differences. Other language assets,
  wrong/mixed-language review and remaining UI message translation stay open.

## 2026-11-17 Keep viewer metadata on Designer transfer errors

- Route missing-page export and page/archive import token failures through the
  existing authenticated Designer error frame. Retain status/messages and keep
  failures HTML without attachment disposition.
- Add Arabic profile/Finnish override checks for those 403/404 paths and require HTML
  metadata/no download headers across the negative frame matrix. Full linked HTTP/
  no-JavaScript/no-cookie browser and CLI HTTP suites pass; successful JSON/ZIP
  downloads and filenames remain covered by existing transfer regressions.
- Remaining localization work is translation data/messages, broader error coverage
  and physical controls/responsive/retro acceptance; the known bare UI error bodies
  in these handlers are now framed.

## 2026-11-17 Keep viewer metadata on Admin operation errors

- Render domain/account validation, bad-token and storage failures with explicit
  authenticated request context and escaped prose through the shared viewer frame.
  Preserve existing statuses and transaction behavior.
- Verify Arabic/Finnish domain token/host/action failures and forced registry insert
  failure. Force account disable failure, checking unchanged flags and member access
  after rolled-back token revocation. Both backends pass complete Admin HTTP suites.
- Live maintained FerretDB/HTTP checks also pass on linked/CLI backends, including
  Mongo profile changes, BSON preservation, private web sessions, restart and shared
  revocation. Three early Designer import/export responses remain for the next step.

## 2026-11-17 Mirror data-table toolbar and pagination

- Mirror search/pagination cells structurally, retaining logical leading/trailing
  placement when table direction is ignored. Reverse physical previous/next order
  and arrow captions in RTL while isolating their glyph direction; keep logical
  page-number deltas and existing query/session/locale state.
- Reproduce missing RTL toolbar source order, then verify both directions in HTTP
  and no-JavaScript/no-cookie Chromium, including ignored-dir geometry and actual
  next/previous navigation. CLI also checks filtered pagination with one selected
  column, search text and locale intact; full linked/CLI browser suites pass.
- Reconcile the language TODO status so completed controls/errors no longer appear
  as stale remaining steps. Other messages/error routes and actual responsive/retro
  acceptance remain open.

## 2026-11-17 Mirror Designer data-table columns structurally

- Emit visible RTL headers/cells in reverse logical order with explicit LTR table
  flow and native cell text direction. Preserve original row-field indices and
  editable URL bindings; LTR and selected-column behavior remain consistent.
- Reproduce the missing RTL source reversal in HTTP, then verify source order,
  selected columns and locale-preserving edit links on both SQLite backends.
  No-JavaScript/no-cookie Chromium checks header/cell geometry, column selection
  and structural order when table direction is overridden to simulate ignored dir.
- Full linked HTTP/browser and CLI HTTP suites pass. Toolbar/pagination and real
  retro-platform acceptance remain part of the broader UI audit.

## 2026-11-17 Isolate Designer movement arrow captions

- Give Designer movement inputs explicit LTR text direction so physical ASCII
  left/right arrow captions cannot inherit RTL glyph mirroring. Keep surrounding
  page/widget labels in their existing direction and retain movement semantics.
- Reproduce inherited RTL with a computed-style browser assertion, then verify
  both captions use LTR alongside actual physical movement checks. The complete
  linked HTTP/no-JavaScript/no-cookie Chromium suite passes after the fix.
- Broader table/control and retro-platform acceptance remains open.

## 2026-11-17 Honor published board widget direction

- Pass resolved page direction/origin URL into data-view callbacks and render board
  widgets with that direction. Include widget identity and return to the originating
  page with locale/session intact after actions.
- Re-read the widget's enabled accessible page and matching board binding before
  interpreting physical moves. Reject missing/disabled/rebound contexts rather than
  trusting a posted direction flag; retain direct-board viewer-language behavior.
- Verify fixed RTL/LTR and automatic page directions, reversible physical card moves,
  source ordering and origin redirects. Negative HTTP cases preserve card data;
  a board writer cannot borrow an admin-only page's saved override.
- Full linked/CLI HTTP and no-JavaScript/no-cookie Chromium suites pass. CLI also
  verifies the added page-role rejection and intermediate browser move assertions.
  Wider UI/translation/retro acceptance remains open.

## 2026-11-17 Keep viewer metadata on authentication errors

- Add an escaped public authentication error frame for sign-in rate/session failures,
  enrollment admission/start failures, reserved-admin registration denial and failed
  post-registration session issuance. Resolve request/header language without a
  profile lookup, retaining existing status/messages and preset response headers.
- Verify sign-in/setup/confirmation 429 metadata with Retry-After, reserved registration
  denial and no cookies/credentials. Force enrollment storage failure to verify 500,
  no-store/no-referrer, no setup secret and unchanged account/pending state.
- Enrollment scenarios pass on linked/CLI backends; full Admin HTTP suites also pass
  on both. Translating the remaining authentication instructions/messages stays open.

## 2026-11-17 Keep viewer metadata on early board move errors

- Render missing-session, forbidden-selection, bad-token and invalid-drop failures
  through a shared local error frame with existing status/messages and escaped prose.
  Clear failed session identity before resolving public language; valid failures use
  their authenticated tenant-bound profile and validated request overrides.
- Add Arabic/Finnish rejection cases, invalid-session header fallback and signed
  invalid-drop checks, retaining card title/list/swimlane. Linked HTTP and the full
  CLI HTTP/no-JavaScript/no-cookie browser suites pass, including RTL card/list and
  Designer movement, uploads, clones and selection/drag regressions.
- Authentication/enrollment errors and translated messages remain open.

## 2026-11-17 Keep language metadata on UI not-found frames

- Render unknown-domain UI failures using validated query/posted/header language
  without a tenant/profile context. Render missing/inaccessible boards and known
  tenant route misses through the normal viewer frame. Preserve generic 404 text.
- Add a UI GET/POST matrix for Arabic/Finnish overrides and Hebrew header fallback,
  verify unknown hosts create no registry entry and inaccessible boards disclose no
  private content. Retain the API tenant error's separate JSON response format.
- Linked and CLI HTTP suites pass; CLI also covers additional authenticated
  profile-based board/route misses. Other mutation/authentication errors and
  translated messages remain open.

## 2026-11-17 Retain viewer metadata on selection errors

- Pass authenticated tenant/session/request context into the board selection error
  renderer and use the shared viewer frame for empty/invalid selections, failed
  saves, deletes, clones and attachment exports. Keep escaped prose and failure status.
- Add Arabic/Finnish invalid-action HTTP cases that assert Content-Language/Vary,
  HTML/body direction and unchanged card title/list/swimlane. Full linked and CLI
  HTTP suites pass, including existing mutation/rollback/authorization regressions.
- Other early route errors and translated error text remain open.

## 2026-11-17 Retain viewer metadata on administrator denial

- Render tenant-administrator and reserved Global Admin 403 pages through the shared
  viewer frame, using the denied authenticated account's tenant-bound profile and
  validated query/posted language. Keep existing role/host restrictions and statuses.
- Add supported GET/POST denial checks across Admin and Designer with separate
  Arabic/Hebrew accounts, Finnish overrides and invalid-choice profile fallback.
  Verify matching language/header/direction metadata and unchanged profile values.
- Full linked and CLI HTTP suites pass. Unknown-domain, other early errors and
  translated denial prose remain part of the remaining localization work.

## 2026-11-17 Keep viewer metadata on Designer errors

- Pass request, database and authenticated session explicitly into Designer error
  rendering. Use the shared viewer frame for validation, missing objects, bad action
  tokens and schema failures, including the missing-page editor response.
- Retain escaped error prose and existing status/authorization behavior while adding
  matching Content-Language/Vary and HTML/body language/direction metadata.
- Add real HTTP 400/403/404 checks for query/posted language, invalid-choice profile
  fallback and unchanged profile data. Full linked and CLI HTTP suites pass.
- Earlier tenant/authentication gates, other error routes and translated error prose
  remain open; this completes only authenticated Designer frame metadata.

## 2026-11-17 Restore Japanese Japan language asset

- Replace the broken Japanese Japan symlink with a physical portable locale,
  retaining 2,090 maintained regional source values and seven existing Japanese
  compatibility phrases. Translate the legacy membership restriction and zoom hint;
  preserve the two literal activity title templates and English key order.
- Add physical-file, catalog, native-script/vocabulary, compatibility-prose and
  exact argument-inventory regressions. Catalog/token/negotiation/UTF-8 readers and
  all 153 installed-identity authentication forms pass on linked and CLI backends.
- 92 source entries still need assets; 1,149 existing contextual token differences
  and wider translation quality/application UI work remain open.

## 2026-11-17 Register Portuguese Portugal source alias

- Map the hyphenated Portugal source loader to the protected existing `pt_PT.jsn`
  file, sharing it with the underscore source alias. Preserve both exact identities
  and native names without copying or overwriting translation data.
- Regenerate matching catalogs with 152 installed identities and 93 source entries
  still lacking local assets. Require both Portugal aliases to share the expected
  portable filename in regression coverage.
- Catalog, negotiation, UTF-8 readers and every installed-identity authentication
  form pass with linked and CLI SQLite backends. Translation quality remains open.

## 2026-11-17 Restore Colombian Spanish language asset

- Replace the broken Colombian Spanish symlink with a physical portable asset,
  retaining all 2,090 maintained regional source values. Supply the eleven legacy
  keys from three existing Spanish phrases, six direct translations and two
  code-only title templates, in local English key order.
- Add physical-file/catalog/vocabulary/legacy-prose and exact token-inventory
  regressions. Catalog, token audit, negotiation and UTF-8 reader tests pass;
  authentication forms render for all 151 installed languages on both backends.
- 94 source languages still need assets, and the existing token audit remains at
  1,149 contextual differences. Translation quality review remains open.

## 2026-11-17 Restore French regional language assets

- Replace broken French Belgium/Canada symlinks with physical portable locale
  files and register both source identities. Reuse 2,090 maintained regional values,
  eight existing French compatibility phrases and two literal title templates;
  translate the removed board-members restriction into French.
- Preserve local English key order and exact argument inventories across all
  2,101 keys per locale. Add physical-file, catalog, vocabulary and legacy-prose
  regressions without freezing future human phrasing improvements.
- Catalog, token, language negotiation and UTF-8 readers pass; all 150 installed
  languages render authentication forms on linked and CLI backends. The audit stays
  at 1,149 outstanding token differences; 95 source languages still need assets.

## 2026-11-17 Register existing Khmer and Russian regional assets

- Map Khmer/Cambodia and Russian/Russia source loaders to the existing portable
  `km_KH.jsn` and `ru_RU.jsn` files instead of excluding them for filename mismatch.
  Keep native catalog names, source identities and every translation byte unchanged.
- Regenerate matching browser/data catalogs: 148 languages are installed and 97
  source languages still need assets. Add explicit mapping regressions.
- Catalog validation, all-identity negotiation and UTF-8 translation readers pass;
  all installed-language sign-in/registration/setup rendering passes with linked
  and CLI SQLite backends. Translation quality and remaining assets stay open.

## 2026-11-17 Honor Designer page direction when moving widgets

- Resolve saved page direction and viewer language before translating a horizontal
  Designer move into a logical column change. Saved RTL overrides an English viewer;
  retain vertical movement, bounds, span-collision and action authorization checks.
- Add HTTP checks for RTL span collisions, boundary no-ops and reversible logical
  column changes, plus no-JavaScript/no-cookie Chromium geometry assertions for
  both physical arrow directions. The full linked-backend HTTP/browser suite passes.
- Broader directional-control rendering, responsive colors and actual retro-platform
  acceptance remain open; this does not close the language/RTL checklist.

## 2026-11-17 Move RTL selections toward physical neighbors

- Resolve the validated viewer language at the authenticated board move endpoint
  and invert horizontal logical deltas for RTL card relocation and list reordering.
  Keep direct kernel callers' default logical semantics, vertical moves, explicit
  drag destinations and existing authorization/action-token checks.
- Verify reversible no-JavaScript/no-cookie Arabic card moves by destination cells
  and list moves by physical geometry, restoring the original fixtures. Full linked
  and CLI SQLite HTTP/browser suites pass; linked runs covered the card flow and
  CLI runs also covered the new list geometry checks.
- Designer widget arrows and broader RTL/retro acceptance remain open.

## 2026-11-17 Follow physical neighbors in RTL board view links

- Reverse horizontal viewport coordinate deltas for RTL boards, so View left
  opens the logical next list and View right opens the previous list. Preserve
  existing bounds checks, vertical navigation and locale/session links.
- Extend the no-JavaScript/no-cookie Arabic browser flow to follow both links,
  verify logical X values and inspect the actual displayed list. The complete
  linked-backend HTTP/browser suite passes, including existing LTR navigation.
- Selection moves and Designer widget arrows remain in the direction audit.

## 2026-11-17 Mirror board columns and minimap once

- Prevent inherited RTL table direction from reversing the board's already-reversed
  source columns a second time. Keep explicit RTL text direction in list headers
  and card cells; emit minimap columns in the same structural order as the board.
  Logical list IDs and minimap coordinates stay unchanged.
- Reproduce the wrong physical column placement in no-JavaScript/no-cookie Chromium,
  then verify the first logical list and its minimap link both appear on the right.
  The complete linked-backend HTTP/browser suite passes after the fix.
- Directional move semantics, viewport navigation labels and Designer widget arrows
  still require the remaining RTL audit; retro hardware is not verified here.

## 2026-11-17 Keep RTL keypad buttons in physical order

- Give the shared movement keypad an explicit left-to-right table direction so
  an RTL page cannot place the left button on the right and vice versa. HTML 3.2
  browsers retain their existing source order.
- Reproduce the defect with a no-JavaScript/no-cookie Chromium geometry assertion
  on the Arabic board. Verify left/down/right positions and up above down, then
  pass the complete linked-backend HTTP and browser suite after the fix.
- Board/minimap mirroring, logical versus physical movement and Designer widget
  arrows remain part of the open RTL audit.

## 2026-11-17 Restore Italian and Swedish display arguments

- Restore the missing Italian list-title `%s` and the translated Swedish result
  range/count argument names from the current matching WeKan locale references.
  Compare stripped token spans before replacing: every surrounding prose character,
  other value and English key order stays unchanged.
- Record both keys for exact English token-inventory regression coverage. The token
  suite passes; the audit now leaves 1,149 differences for contextual review.

## 2026-11-17 Restore code-only activity title arguments

- Restore five malformed activity title templates in Indonesian, Georgian, Thai
  and the two Vietnamese locale files to the exact English argument inventory.
  Limit this repair to the two known code-only title keys and values containing
  only argument containers and punctuation; preserve values containing prose.
- Extend offline repair and regression coverage for translated names, single
  fences, missing arguments and empty templates, with explicit prose refusals.
  Verify all five production changes and unchanged values/key order against HEAD.
- Token, Acehnese and Bulgarian regressions pass. The audit leaves 1,151 ambiguous
  differences for contextual review; other localization and server tasks remain.

## 2026-11-17 Replace the wrong-language Acehnese seed

- Replace the Malay/Indonesian seed in `ace.jsn` with the current Acehnese source
  for 2,090 shared keys. Keep English key order and exact underscore/percent argument
  inventories across all 2,101 values; code-only legacy title templates stay literal.
- Fill nine removed-source compatibility phrases using the maintained Acehnese UI
  vocabulary and dictionary/grammar references. These nine legacy prose phrases are
  low confidence and remain open to native-speaker refinement.
- Add vocabulary/core/activity/legacy-label regressions that distinguish the old seed
  despite sharing a Latin script. Token records and installed-language reader checks
  pass; rendered form coverage checks the updated native labels on both backends.
- The ambiguous token audit now has 1,156 remaining differences. Other language data,
  missing locales and remaining application messages still need work.

## 2026-11-17 Correct a Serbian seed in Bulgarian activity text

- Replace the Serbian `act-setCustomField` value in the Bulgarian locale with
  the current Bulgarian source translation. Restore its complete `__board__`
  token while preserving every other Bulgarian value and key order.
- Add vocabulary checks against the Serbian seed, Bulgarian-specific word forms
  and the exact English placeholder inventory; script checks alone are insufficient.
  Token-repair and installed-language reader tests pass.
- The ambiguous token audit now has 1,158 remaining differences. Other mixed-language
  seeds and missing language assets remain open.

## 2026-11-17 Repair unambiguous translation tokens

- Restore 233 placeholder spellings/cases in 86 locale files from the corresponding
  English key. Repair only a unique unmatched argument or a uniquely matched case
  difference; leave missing/repeated/malformed/ambiguous slots for contextual review.
- Preserve all surrounding prose, other translation values and key order. Treat
  URL percent octets as data while retaining real named/printf arguments in URLs;
  include non-Latin token names and exact printf width/precision spelling.
- Add an offline audit/apply tool with flat/unique/UTF-8 input checks, symlink
  isolation, stale-input refusal and staged file replacement under TMPDIR. Record
  repaired keys so regression tests compare their inventories with English without
  freezing future human prose improvements.
- Verify synthetic Unicode/format/URL/ambiguity cases, dry run, guarded writes,
  unchanged human text/key order, idempotence and all recorded inventories. Compare
  every production change against the previous commit; only token spans changed.
  Installed-language reader/catalog tests also pass.
- 1,159 ambiguous token differences, wrong/mixed-language auditing and the missing
  language assets remain open; this batch does not declare translation data complete.

## 2026-11-17 Share viewer language across page frames

- Resolve query/posted language, the authenticated tenant-bound profile and standard
  Accept-Language through one viewer helper. Keep malformed/non-string profile values
  on fallback and retain explicit saved page-direction overrides.
- Emit matching HTML language/body direction and Content-Language/Vary metadata for
  home, board, Admin, Designer index/editor, published pages and selection edit/delete
  forms. Keep saved published doctypes and private enrollment headers intact.
- Verify profile/header/query/posted precedence across those real HTTP routes,
  fixed-direction pages and unchanged profiles on both backends. Live Mongo profile
  changes update matching headers/HTML while preserving typed BSON fields.
- Chromium layout/navigation/selection regressions pass with JavaScript/cookies
  disabled. Pin native HTTP test data/mode explicitly to their temporary fixture.
- Remaining translations, early error-frame metadata, physical RTL controls and
  additional language assets remain in the checklist.

## 2026-11-17 Honor saved Designer page doctypes

- Emit HTML 4.01 Transitional for a published page saved with `doctype=html4`.
  The renderer previously emitted the HTML 3.2 declaration for both saved choices.
  Retain HTML 3.2 for `html32` and the existing default page wrappers.
- Verify actual published HTML4/HTML3.2 round trips and invalid-doctype refusal on
  both HTTP backends. Chromium checks the HTML4 public identifier and standards
  parsing mode while exercising required fields, spans, RTL and no-JS sorting.
- Responsive colors and retro-browser/platform verification remain in the checklist.

## 2026-11-17 Retain locale through board and Designer navigation

- Carry validated query/posted language as transient rendering context. Keep it out
  of serialized session metadata and restore it after action-token verification.
  Include it in signed-action form fields and table search GET forms.
- Preserve locale in home/board/minimap/view links, selection returns, Designer
  edit/preview/export/mutation redirects and admin navigation/re-login. Keep session
  and locale query values before fragments and recognize existing encoded parameter
  names without confusing text inside a value for a parameter name.
- Encode search text and dynamic record IDs in generated URLs so literal query
  characters retain their value instead of becoming locale or identity parameters.
  Keep selected profile preferences unchanged and requests without explicit locale
  independent of earlier requests.
- Verify both-backend session identity/counter/idle boundaries plus actual HTTP
  links, GET/POST fields, mutation redirects, encoded search/IDs and fragments.
  No-JavaScript/no-cookie Chromium follows board/clear/home/admin/Designer/save;
  live shared-store authentication and BSON regressions also pass.
- Update older denial-text assertions to the installed translations while retaining
  all disabled-account, credential, factor and revocation checks. Remaining page
  translations, direction coverage and additional language assets stay in TODO.

## 2026-11-17 Translate enrollment credential and confirmation labels

- Reuse per-request translation readers for setup username/password/start labels,
  OTP code/confirm labels and sign-in links in enrollment and confirmation results.
  Escape text and attribute values while retaining the existing private form fields,
  proof checks, replay boundaries, response controls and language propagation.
- Verify every installed setup-form language on linked/CLI HTTP backends, Arabic
  OTP confirmation labels in the actual registration/enrollment/sign-in flow and
  no-JavaScript/no-cookie Chromium registration/setup/confirmation/login.
- Setup titles/instructions, retry explanations and completion/policy notices still
  need dedicated localized messages; this does not close the localization checklist.

## 2026-11-17 Translate registration forms and validation

- Reuse installed translations for registration title/button, username/password/
  confirmation labels and sign-in link. Add a separate native-name registration
  language picker with no JavaScript or credential fields in its GET submission.
- Re-render translated, empty forms for missing credentials, password mismatch,
  duplicate username and account-creation failure. Keep locale/RTL through retry
  without reflecting entered secrets. Use the shared invalid-credentials label for
  failed sign-in, retaining English fallback when translation assets are absent.
- Verify every installed registration language on both HTTP backends, Finnish
  validation errors, blank credential retries and duplicate-account messages.
  Chromium exercises Finnish registration with JavaScript/cookies disabled before
  continuing through the existing required-factor setup/login flow.
- First-admin notices, account-creation completion/policy messages, enrollment text
  and the rest of the application still need localized messages.

## 2026-11-17 Carry language through registration and enrollment

- Keep validated language choices in sign-in registration/setup links, registration
  forms/errors and session redirects, OTP setup/confirmation forms, retries and
  completion links. Ignore unsupported choices instead of reflecting them into URLs.
- Render registration/enrollment language/direction and Content-Language/Vary
  metadata while retaining no-store/no-referrer controls on private enrollment.
  Credential fields and setup tokens remain in POST bodies; only language is added
  to public flow URLs. Existing no-language direct requests remain supported.
- Verify required-factor Arabic registration, password failure, setup, invalid-code
  retry, confirmation and fresh-code sign-in on both backends. Assert URL state
  contains no username/password/secret/setup token, and reject unsafe language input.
- Enrollment/registration text still needs localization; this step carries preference
  state without claiming all authentication messages or general navigation translated.

## 2026-11-17 Select and retain sign-in language

- Add a plain GET language picker using installed native names and the selected
  locale. Escape option names/values and apply labels, with no onchange script,
  cookies or credential fields in the language-selection form.
- Re-render the translated form after failed login without reflecting username,
  password or OTP. Retain its locale and RTL metadata for retry. Keep a valid
  explicit choice in the successful session redirect without writing profile data.
- Verify every installed option, selected state, native names, credential secrecy,
  redirect state and hostile option/text escaping on linked/CLI HTTP backends.
  Chromium checks exercise Finnish/Arabic selection without JavaScript/cookies.
- Language propagation through enrollment/registration and general navigation,
  remaining translated messages/pages and missing language assets remain open.

## 2026-11-17 Render translated sign-in labels

- Add a per-page translation reader for the selected installed language and English
  fallback. Missing, empty, wrong-type or malformed local values fall back safely;
  unknown keys retain an explicit caller fallback. Load bounded disk/embedded
  assets without mutable global request language or whole-catalog text caches.
- Translate sign-in title, username/password/OTP labels and account-creation link
  from the existing assets. Escape text and attributes at rendering boundaries;
  preserve literal format/underscore tokens in the reader without interpreting them.
- Emit HTML language/direction and Content-Language/Vary headers. Keep selected
  language in the form's POST query, with unchanged credential field names and
  no script/cookie requirement. Missing assets retain the standalone English form.
- Verify UTF-8 lookup across every installed language, fallback/error cases and
  rendered labels/headers/forms and hostile-markup escaping on both HTTP backends.
  No-JavaScript/no-cookie Chromium enrollment/login also passes with the translated
  form; broader page/error/OTP-flow localization and language
  navigation/pickers remain in TODO.

## 2026-11-17 Negotiate server language and page direction

- Load an immutable, validated server catalog before request threads start, using
  embedded assets before disk and a bounded asset reader. Invalid or absent catalogs
  retain English fallback; unsafe filenames, duplicate identities and wrong field
  types cannot become lookup paths.
- Resolve explicit language, authenticated profile language, then weighted
  Accept-Language preferences. Support source aliases, separator normalization,
  regional parents and legacy Hebrew codes; skip malformed/zero-quality ranges.
  Read the framework's standard AcceptLanguage property so real HTTP headers work.
- Apply catalog RTL metadata to board, published Designer and Designer editor
  direction. Read only a validated session's string profile.language, preserving
  the profile and its other fields. Explicit page direction still wins.
- Verify every installed language/direction, malformed catalogs, disk/embedded
  lookup, traversal refusal, real linked/CLI HTTP profile/header precedence and
  structural RTL order. Live Mongo profile changes drive HTTP direction while
  retaining typed BSON profile fields.
- Translated labels, language pickers/state preservation, missing translation
  assets and direction across all remaining application pages are still open.

## 2026-11-17 Repair language catalog generation

- Read both current compact WeKan language metadata and the previous literal
  catalog without executing JavaScript. Locate the enclosing WeKan source by
  default, validate identities/paths/types and preserve distinct source aliases.
- Generate matching browser `langs.jsn` and strict JSON `locales.jsn` catalogs.
  Advertise existing translation files only, retain the short Valencian filename,
  require English fallback, and use the source's native language names/direction.
  Existing translation bytes remain unchanged; broken legacy aliases are excluded.
- Regenerate 146 installed language entries. Report 99 additional source languages
  awaiting local translation files; server selection/rendering, profile/header
  negotiation, complete translation imports and RTL integration remain open.
- Verify compact/literal round trips, Unicode/escaping, malformed metadata refusal,
  failed-input retention and exact browser/data catalog agreement.

## 2026-11-17 Stop Unix HTTP and maintenance cleanly

- Handle SIGTERM/SIGINT by setting a flag only. Poll it from the accept loop,
  including connection admission under continuous traffic; perform object and thread
  cleanup outside the signal handler. Keep handlers active through worker joining.
- Track connection lifetimes under a lock. After a one-second request drain,
  shut down remaining sockets before framework destruction so incomplete reads wake
  without touching a reused descriptor. Drain HTTP threads before closing tenant
  handles, then join maintenance and restore the previous signal handlers.
- Verify idle, busy and incomplete requests, repeated signals, successful cleanup,
  exit status zero, immediate port/database reuse and SQLite integrity on linked/CLI
  backends. Native and live shared HTTP workflows also pass through the custom server.
- Native Windows console controls and retro-platform shutdown remain unverified;
  the new signal handlers and tracked sockets are compiled only for Unix.

## 2026-11-17 Open existing shared stores through HTTP

- Add explicit `WELITE_SHARED=1` activation for existing public FerretDB stores,
  installing the guarded root projections when opening a tenant. Keep the admin
  registry native and refuse missing or normalized public stores in shared mode.
- Select the existing canonical `wekan.sqlite` without aliases, copies or renames.
  Refuse ambiguous database files, orphan sidecars and long shared filenames in
  strict 8.3 mode. Ordinary mode refuses source storage instead of creating a
  normalized database beside it. Validate the mode before tenant initialization.
- Use the same file selection for idle maintenance discovery. Verify linked/CLI
  HTTP login, Mongo-to-HTTP reads, HTTP-to-Mongo card writes, BSON preservation,
  private browser sessions, API restart persistence and shared revocation with the
  actual FerretDB server. Exercise filename refusal cases without creating files.
- Fresh shared creation/default activation, portable shared filenames, migration,
  Mongo-managed index/cache parity and full Meteor application workflows remain open.

## 2026-11-17 Maintain normalized legacy-store expiry

- Add a legacy-store sweep for the existing normalized token layout. Remove expired
  credentials, optional credential/orphan metadata and optional pending enrollment at
  inclusive deadlines, retaining valid sessions and OTP replay boundaries.
- Validate expected text columns/primary keys and pending/checkpoint layouts. Snapshot
  inspected schemas inside transaction guards, refuse mixed FerretDB/native stores and
  avoid creating optional auth or shared/history tables. Only the private checkpoint is
  added to a supported older store.
- Commit the ten-minute checkpoint and cleanup atomically. Ignored metadata/token/setup
  deletion or checkpoint seed/update rolls back; backwards clocks and stale concurrent
  claims cannot advance work. Keep optional-metadata-free older stores supported.
- Dispatch both layouts in the idle worker and wake it for newly opened legacy stores.
  Verify linked/CLI equality, schema refusal, rollback, concurrency, replay retention and
  actual idle cleanup. Shared interoperability and broad HTTP regressions also pass.
- Broader resume-policy parity, process-signal lifecycle, actual shared-store activation,
  migration/filename policy and full Meteor application/observer workflows remain open.

## 2026-11-17 Expire private pending enrollment during maintenance

- Remove expired private enrollment records in the existing shared-store sweep
  transaction, using the same inclusive second-based deadline as confirmation.
  Assert deletion succeeded before committing; ignored writes roll back shared/local
  credential cleanup, pending removal and the durable checkpoint together.
- Retain unexpired setup records and all OTP replay boundaries. Cleanup neither
  activates a factor nor publishes pending secrets into shared account documents.
- Verify real pending setup at equality, unexpired retention, ignored-delete rollback
  and idle-worker removal on linked/CLI SQLite. Enrollment proof, activation, replay
  and binding/expiry regressions also pass on both backends.
- Normalized legacy-store maintenance, broader resume-policy parity, process-signal
  lifecycle and full shared-store/application activation remain open.

## 2026-11-17 Sweep expired local credentials in shared stores

- Extend the due shared-store transaction to retire linked shared hash/legacy records,
  delete expired private credentials and metadata, and remove orphan metadata. Local
  expiry is inclusive at its committed deadline; shared age pruning keeps its existing
  strict-before cutoff. Healthy sibling sessions/accounts remain intact.
- Add typed digest-set retirement and the pure SQLite Meteor-hash helper. Build commands
  from distinct matching source records, using a private source/user/hash index instead
  of serializing accumulated private history. Preserve shifted BSON schemas and unknown
  scalar/object siblings.
- Preserve source-bound identity before deleting older/unlinked local rows, and retain
  seen history. Unknown legacy hashes stay on Meteor's expiry schedule until raw bearer
  observation can revoke them; never guess another session's hash or log out all siblings.
- Assert each cleanup stage before proceeding. Ignored source, metadata, token, link and
  history writes roll back private/shared changes and the checkpoint together. OTP replay
  boundaries and pending enrollment remain untouched.
- Verify linked/CLI equality, hashed/raw forms, BSON/scalar preservation, orphan cleanup,
  rollback/retry, sibling isolation and actual idle-worker private/shared cleanup. Resume
  and native/private token regressions pass. Normalized-store/pending-state maintenance,
  broader policy parity and application/observer activation remain open.

## 2026-11-17 Source-bound shared bearer links

- Add owned private `_wl_pair` metadata linking a local bearer digest to its account,
  Meteor digest and source UUID. Commit links with shared issuance/adoption and assert
  ignored writes cannot leave partially issued credentials or consumed OTP state.
- Backfill known account/source identity for older active API rows with an explicitly
  unknown shared hash. Never infer a hash from timestamps. A subsequently validated raw
  bearer fills that hash; native/browser credentials keep their existing format.
- Retain identity links after local deletion so a later raw request can still revoke its
  scoped shared record. Keep history blocking re-adoption. Remove obsolete-source links
  atomically when rebinding to a new users collection.
- Verify linked/CLI mapping, ignored writes/backfill, lazy enrichment, adoption rollback,
  post-local-deletion targeted revocation and source migration/ignored-cleanup rollback;
  native token suites pass.
- This is the linkage prerequisite for local background cleanup; the sweep still removes
  shared expired records only. Legacy unknown-hash handling and local cleanup remain open.

## 2026-11-17 Discover idle tenants before first access

- Give the HTTP maintenance worker its configured data root. Discover existing local,
  admin and enabled canonical-domain stores on startup and each polling pass, using
  registry numeric short-directory keys rather than host strings as paths.
- Refresh eligibility without a request: newly enabled/registered domains join the next
  pass; disabled, orphaned, invalid-host and missing stores are skipped. Discovery does
  not provision directories or schemas. Registry failures are isolated and retried.
- Keep explicit-path mode for standalone callers. Root-based discovery is authoritative
  when configured; tenant registration wakes a refresh. Native/registry stores without
  a shared users view are skipped without recording false sweep failures.
- Verify startup/idle discovery, registry changes and read-failure recovery on independent
  backups of actual
  shared data on linked/CLI SQLite, with no HTTP request. Existing live worker/interop
  and both-backend HTTP enrollment/registration regressions pass.
- Local credential cleanup, broader resume-policy parity, actual shared-store activation,
  filename/sidecar policy and application/observer workflows remain outstanding.

## 2026-11-16 Background shared expiry lifecycle

- Add a worker that maintains registered shared stores during idle HTTP periods, with
  one-minute polling and the existing durable ten-minute sweep checkpoint. Deduplicate
  absolute paths and wake promptly when a new store registers.
- Use separate per-pass database connections; never pass request handles to the worker.
  Isolate failed stores, count failed passes and retry without advancing a failed sweep.
  Missing files are skipped and native stores are not swept. Termination wakes and joins
  the worker, including an in-progress transaction, before releasing its state.
- Start/stop maintenance around the HTTP run loop and register shared stores through
  both cached and newly opened tenant handles. Unsupported stores do not break requests.
- Verify linked/CLI live idle cleanup, an observed failing pass followed by recovery,
  repeated work, retained BSON, native/missing-store isolation and clean worker shutdown.
  Both-backend HTTP enrollment/registration regressions also pass.
- Discovery of existing tenants before their first request, local credential cleanup,
  shared-store activation and application/observer workflows remain open.

## 2026-11-16 Guarded shared expiry sweep

- Add owned durable `_wl_sweep` scheduling state and a ten-minute due-check kernel.
  Calculate the cutoff with binary64 lifetime subtraction followed by Date truncation,
  then remove strictly older Date/legacy numeric records across shared accounts.
- Commit the due timestamp and every typed edit together. Bind work to source/settings
  snapshots, reject backwards clocks and concurrent stale claims, and assert cleanup
  and checkpoint writes succeeded. Failed/ignored writes roll back all accounts and
  scheduling state. Retained BSON types, precision, unknowns and token history survive.
- Verify linked/CLI live due boundaries, concurrent callers, ignored account/checkpoint
  updates, rollback/retry, reinstall, fractional cutoffs against Node.js and stale source.
- The callable sweep is not yet a running background service. Local credential cleanup,
  the HTTP timer hook and full shared-store/application activation remain to be connected.

## 2026-11-16 Adopt existing shared Meteor bearers

- On API validation, adopt a previously unseen shared hash or legacy raw bearer only
  from one current account with valid typed expiry and an allowed account policy.
  Preserve the original issue/expiry timestamps and bind local metadata to the current
  credential and optional OTP factor. Resume does not consume a fresh OTP code.
- Guard the transaction with the users-source, full source document, Settings, policy,
  global account-match count and absent local/history snapshots. Atomically create local
  credential/metadata/history and convert a legacy record, asserting both local rows and
  the resulting shared document. Failed/ignored writes roll back every effect.
- Keep existing web/client checks, expiry and observed revocation. Seen digests prevent
  recreating deleted local credentials from restored shared records. Concurrent validators
  may share one successful adoption and then use the same committed authorization.
- Verify live linked/CLI hashed/legacy adoption, concurrency, exact BSON and original
  expiry, ignored local/shared writes, retry, expiration, duplicate ownership, disabling,
  credential-change revocation and restored-record denial. Native token regressions pass.
- Broader resume-policy parity, scheduled expiry, normal shared-store activation and full
  Meteor application round trips remain outstanding.

## 2026-11-16 Durable shared bearer history

- Add owned private `_wl_seen` storage containing local bearer digests. Backfill current
  credentials before source cleanup, and retain history through token/account deletion,
  source UUID changes and legacy unbound-store migration.
- Record inserts, digest updates (old and new) and deletions in the credential's own
  transaction. Assert history writes succeeded so ignored/failed writes cannot commit
  partial issuance or revocation; incomplete installer backfill also rolls back.
- Verify live linked/CLI history creation, upgrade backfill, ignored-write rollback,
  SQL digest changes and retention after revocation/reinstall/source migration.
- This prepares the no-resurrection guard for existing-bearer adoption. Automatic
  adoption remains disabled until it checks this history and atomically validates and
  records source membership, account policy and original expiry.

## 2026-11-16 Typed legacy resume conversion

- Add an atomic `wl_resume` convert operation for one raw Meteor bearer. Replace the
  raw field with its SHA256/base64 hash while retaining the original timestamp/type,
  unknown fields and sibling BSON metadata. Never refresh the issue time.
- If a hash was already installed, retain its timestamp and remove matching raw
  records. Repeated/concurrent conversion is idempotent. Refuse duplicate hash ownership
  within the document, ambiguous raw-only entries, hybrid records and invalid timestamps.
- Verify TEXT/JSONB conversion, 16 simultaneous callers, already-hashed races, fractional
  legacy timestamps, rejection without mutation and transaction rollback on both SQLite
  backends. Live FerretDB tests check concurrent conversion and exact BSON preservation.
- This is a storage operation, not bearer authorization: expiry/policy/source checks,
  cross-account ambiguity and atomic local adoption must be integrated before existing
  Meteor credentials can authenticate through it.

## 2026-11-16 Fractional shared API lifetimes

- Activate decimal/scientific fractional login-expiration days in shared configuration,
  password/OTP issuance and bearer validation. Preserve binary64 milliseconds until
  Date truncation; local expiry and the existing REST response retain the committed
  millisecond timestamp. A submillisecond duration does not become a one-second grant.
- Bind expiry computation and insertion to the same source/settings snapshot. Keep the
  seconds-valued caller parameter as a rounded-up request marker, never as the shared
  expiry duration. Native-store and browser lifetimes retain their existing behavior.
- Accept fractional milliseconds in the SQLite resume checker. Verify exact live BSON
  issue-time/local-expiry agreement against Node.js, fractional OTP issuance, stored and
  environment precedence, invalid configuration and fractional SQL expiry boundaries
  on linked/CLI SQLite. Native credential/token regressions also pass.
- Scheduled expiry, legacy conversion and adoption of existing Meteor bearers remain
  outstanding, as do broader shared-store activation and application round trips.

## 2026-11-16 Fractional expiry arithmetic kernel

- Add decimal/scientific day parsing and IEEE binary64 millisecond expiry arithmetic
  matching Meteor's Date construction, including truncation after addition and Date
  range refusal. Empty/zero retains the 90-day default; negative/nonfinite/out-of-policy
  values fail closed. The supported positive day range remains at most 36500.
- Reuse the Date arithmetic in resume validation. Verify 89 vectors against Node.js in
  normal and checked builds, including fractional/submillisecond durations, negative
  timestamps, range boundaries and invalid input; retain both-backend resume regressions.
- Fractional configuration is not activated yet: shared issuer/configuration plumbing
  still uses whole seconds/days. The next step must preserve millisecond expiry through
  issuance, validation and REST responses before lifting that compatibility gate.

## 2026-11-16 Resolve stored account authentication policy

- Resolve shared Settings MFA, LDAP enable/fallback/migration and password-login
  overrides before deployment defaults, including null/empty fallback. Pass explicit
  policy values to the portable kernel without changing process environment variables.
- Use the resolved policy for password lookup, authentication proofs, issuance,
  validation, enrollment and registration. Bind proofs and writes to the source and
  settings snapshot; changed settings reject stale proofs. Denied registration creates
  no account. Observed password disabling revokes credentials durably.
- Verify stored MFA against an opposite deployment default, LDAP override combinations,
  null fallback, settings changes after proof creation and disable/restore behavior with
  live FerretDB on linked/CLI SQLite. Native policy, crypto, enrollment, admin HTTP and
  required-factor registration/enrollment HTTP regressions pass on both backends.
- Existing Meteor bearer adoption, fractional lifetimes, scheduled expiry, legacy
  conversion and broader account configuration remain open.

## 2026-11-16 Paired shared API bearer issuance

- On shared stores, commit API credentials/authmeta, optional OTP consumption and a
  typed Meteor resume record together. Refuse reused shared hashes/plain bearers across
  accounts and assert the shared append succeeded; failed/ignored writes roll back all
  local/shared effects. Browser sessions remain private and client-bound.
- Require both local authorization metadata and one unambiguous, unexpired shared record
  for co-issued API validation. Mongo removal/expiry or duplicate ownership invalidates
  the local bearer through targeted revocation. Restoring a removed source record alone
  cannot revive it. Existing private-only shared-store API tokens require a fresh login.
- Read stored loginExpirationInDays before its deployment fallback; return the committed
  local expiry in REST responses. Support default/zero 90 days and whole-day lifetimes
  from 1 to 36500. Reject unsupported values rather than issuing mismatched credentials.
- Snapshot shared settings in the issuance transaction. Refuse conflicting stored versus
  deployment MFA/LDAP policy, disabled password login and enabled SQRL-only identities.
  Direct resolution of differing authentication overrides remains a compatibility gate.
- Verify linked/CLI live paired MFA/password issuance, membership/expiry removal,
  cross-account ambiguity, global collision with OTP rollback/retry, ignored append
  rollback, stored lifetime precedence and policy refusal. Native HTTP/hash/OTP and
  enrollment regressions pass. Fixtures now issue fresh bearers instead of reusing them.
- Existing Meteor bearer adoption, scheduled expiry, broader settings resolution and
  Mongo-managed token indexes remain open; normal shared-store activation is still gated.

## 2026-11-16 Targeted shared token revocation

- Add a transaction fragment that removes one bearer's shared hashed and matching
  legacy plain records plus its scoped local credential/metadata. Keep other sessions,
  pending setup and replay counters untouched. Check source identity and assert no
  matching shared record survived an ignored write before deleting local state.
- Add the typed revoke command; derive its digest from the supplied bearer so a caller
  cannot mismatch raw/hash selectors. Serialize the bearer through escaped JSON,
  including the SQL comparison, rather than putting control bytes into SQL text.
- Connect observed credential/policy failure, local expiry and invalid stored-session
  identity to targeted cleanup. A stale collection removes only local state and never
  edits the replacement collection. Preserve existing IP/user-agent mismatch behavior.
- Centralize the unchanged tenant-scoped private hash for issuance and revocation;
  give invalid enrollment attempt digests their own explicit domain prefix.
- Verify both SQLite backends with hashed/legacy removal, ignored/failed-write rollback,
  unchanged sibling sessions/BSON, missing-token no-op, credential restoration and local
  expiry through live Mongo. Session/kernel and native HTTP account regressions pass.
- Shared bearer issuance/authorization, expiry scheduling and legacy conversion remain
  open; this step connects individual revocation to existing validation failures.

## 2026-11-16 Shared all-user token revocation

- Connect administrator account disabling and OTP enrollment to one transactional
  revocation fragment. Clear shared Meteor resume arrays, including legacy records,
  alongside local token metadata/credentials and pending enrollment tokens.
- Preserve unrelated BSON data and OTP replay boundaries. Leave absent resume paths
  absent, and scope changes to the selected user; re-enabling cannot restore removed
  shared/local bearers or pending setup. Native stores retain their private-token path.
- Guard source identity again inside the transaction and assert shared records are
  actually empty. Failed or ignored physical writes and later local deletion errors
  roll back both revocation and the owning account change.
- Share pending-enrollment schema in a small metadata unit, ensuring it exists within
  revocation's transaction without circular imports or a setup-creation race.
- Verify both SQLite backends with live Mongo enrollment/disable, shared and local
  records, pending cleanup, source changes, forced/ignored writes, rollback/retry,
  account isolation and re-enable behavior. Verify native HTTP account regressions.
- Shared bearer issuance/authorization, per-token revocation and expiry scheduling
  remain open; this step connects the all-user revocation events.

## 2026-11-16 Resume timestamp validation and expiry

- Add typed hashed-token checking with absent/valid/expired/invalid results. Require one
  matching record, a BSON Date or legacy numeric timestamp, and an explicit positive
  lifetime. Reject ambiguous hashes, malformed timestamps and invalid Date ranges;
  failed checks leave output timestamps empty.
- Match the resume expiry boundary: now equal to expiry is expired. Legacy fractional
  numeric milliseconds follow Date(number) truncation; expiration arithmetic is bounded
  to JavaScript's Date range without integer overflow.
- Add strict-before expiry pruning for Date and numeric records, including legacy plain
  records. Preserve unrelated/malformed timestamp records and shifted sibling schemas.
  Expose pure wl_rescheck alongside wl_resume on linked/CLI SQLite.
- Verify both backends with exact boundaries, future stamps, lifetime/range failures,
  legacy fractions, duplicates and live Mongo typed pruning/BSON preservation.
- Shared bearer authorization/issuance and revocation remain open. Browser sessions stay
  private so cross-application bearer use cannot bypass their client binding.

## 2026-11-16 Typed Meteor resume-token kernel

- Add Meteor SHA256/base64 token hashing, separate from WeLite's tenant-scoped private
  digest. Verify ASCII, Unicode/NUL and bounded input against Python's independent
  hashlib/base64 results; reject empty/oversized raw tokens and noncanonical digests.
- Add pure append/remove/clear operations on services.resume.loginTokens. New records
  contain a hash and BSON Date; no new raw token is stored. Retain legacy records,
  unknown fields, field order and complete sibling schemas when array positions shift.
- Expose the kernel as wl_resume on linked SQLite and the host-API CLI extension.
  Refuse duplicate appends, invalid commands/dates and malformed parent containers.
  Explicit clear can empty a malformed token value while preserving its parent fields.
- Verify TEXT/JSONB atomic writes and rollback, sixteen concurrent distinct appends
  without lost records, one winner for duplicate appends, shifted Date metadata and
  live Mongo BSON round trips including legacy tokens and precision-sensitive values.
- Keep shared token issuance/validation, expiry, logout/revocation, legacy conversion
  and Mongo token indexes open. This storage kernel does not authorize shared sessions
  or change the existing HTTP/private-token authentication paths.

## 2026-11-16 Physical model unique keys

- Install owned SQLite unique expression indexes for declared model unique keys,
  including usernames. Enforce the existing BINARY/canonical SQL NULL semantics on
  physical FerretDB documents, protecting both SQL views and direct Mongo writes.
- Record index ownership/definition in the adapter registry. Preserve exact owned
  definitions, repair an absent owned index and refuse unowned or altered objects
  without replacing them. Index creation and registry installation remain atomic;
  existing duplicates still require repair rather than rewriting account documents.
- Verify linked/CLI live Mongo duplicate inserts (11000), rejected duplicate updates,
  eight mixed Mongo/SQL writers with one winner, case/NULL/missing values, fresh server
  startup, removed-index repair, altered/unowned refusal and legacy ambiguous-login
  denial with duplicate preflight/repair. Mongo listIndexes metadata is unchanged.
- Keep Meteor-managed sparse/multikey account indexes and registry-cache coordination
  open. These private SQL constraints do not implement Mongo sparse NULL semantics,
  emails/resume-token multikey uniqueness or full Mongo duplicate-update error mapping.

## 2026-11-16 Shared authentication collection identity

- Bind private authentication state to the FerretDB users collection's physical table
  and UUID in an owned source record. Routine adapter reinstall preserves credentials,
  OTP counters and pending setup; replacing the collection invalidates the old state
  even when IDs, usernames and password records are reused.
- Check source identity during account lookup, login/enrollment proof use and web/API
  validation. Carry the observed source condition into token/setup mutations and OTP
  activation transactions, closing changes between the initial read and SQL write.
  Observed stale token validation also removes that credential and web context.
- On a known source change, atomically revoke local tokens/metadata and pending setup,
  reset the old replay ledger and bind the new source. Older unbound adapters revoke
  credentials/setup once while retaining conservative replay boundaries. Tenant attempt
  allowances survive either transition.
- Refuse missing/non-string/wrong-length UUIDs through the source-record constraints;
  failed binding rolls back cleanup and the rest of adapter installation together.
- Verify both backends against actual Mongo collection drop/recreate, reused account
  credentials, normal reinstall, proof rebinding, legacy backfill and malformed-metadata
  rollback. Native password/OTP, enrollment, session and public HTTP tests still pass.
- Mongo account index parity, shared Meteor resume tokens and application activation
  remain open; source identity does not complete those compatibility gates.

## 2026-11-16 HTTP OTP enrollment

- Add plain HTML setup and confirmation forms, linked from sign-in. Require a fresh
  password, display a manual authenticator secret and retain only an opaque setup
  token in the confirmation form. Never place setup secrets/tokens in navigation URLs
  or grant a session before activation; send no-store and no-referrer headers.
- Bind setup to socket peer and user agent. Share durable login allowances with setup
  and confirmation; derive the confirmation account from pending server state so
  posted usernames cannot rotate its budget. Denials return 429 with Retry-After.
- Send newly registered accounts covered by REQUIRE_2FA to enrollment without issuing
  application tokens or returning a misleading account-creation error. After confirming,
  instruct users to wait for a fresh authenticator code and sign in normally.
- Verify both backends through HTTP: required-factor registration, wrong passwords/codes,
  client binding, attempt caps, forwarded-header/username spoofing, setup expiry and
  replacement, restart persistence, failed activation rollback/retry, no early access
  and consumed-code denial. Verify setup, confirmation and sign-in in Chromium with
  JavaScript disabled and Cookie headers removed, plus existing HTTP regressions.
- Shared Mongo account/index/session integration and application activation remain open;
  completing enrollment does not complete the shared-database checklist.

## 2026-11-16 Limited OTP enrollment core

- Add a distinct, unit-owned password proof for accounts without an active factor,
  including accounts covered by REQUIRE_2FA. It cannot authorize application tokens.
  Bind it to the database and credential/policy snapshot, expire it after 30 seconds
  and allow only one successful setup start.
- Generate fresh 20-byte secrets and independent bearer tokens. Keep pending setup in
  private owned storage for five minutes, bound to a server-derived client digest.
  Starting setup leaves shared services unchanged and creates no login token. New setup
  invalidates an earlier pending token; user deletion removes pending secrets.
- Confirm the code and current credentials/policy, then activate the factor, consume its
  counter, remove pending setup and revoke local tokens in one transaction. Deny stale,
  expired, replaced or competing setup, and roll back failed or ignored user updates.
  The activation code cannot be reused for login; a fresh code signs in normally.
- Normalize SQLite JSON-expression subtypes at shared TEXT projection boundaries, so
  json_set updates and JSON-valued inserts reach the typed patcher as text.
- Verify linked/CLI limited proofs, independent OTPs, fresh secrets, binding/expiry,
  snapshot changes, sixteen concurrent confirmations, full rollback/retry, token
  revocation, null factor metadata and schema refusal. Verify shared BSON preservation,
  reinstall and physical user-deletion cleanup against live FerretDB.
- HTTP enrollment forms, setup confirmation routing and admission limiting remain open.
  This step supplies the core; it does not yet expose enrollment to users.

## 2026-11-16 HTTP password and OTP login

- Connect no-cookie web sign-in and REST login to the password/OTP proof factory and
  atomic token issuer. Add an optional six-digit code field to the plain HTML form;
  accept `code` alongside username/password in JSON or form REST requests.
- Reserve durable account/peer/tenant allowances before credential verification on
  both routes. Return 429 with Retry-After when denied; use the actual socket peer,
  ignoring forwarded headers for admission. Both routes share counters across restart.
- Preserve password-only accounts, factor-bound session/API validation and transactional
  replay consumption. Required accounts without an active factor remain denied pending
  enrollment. Return API credentials using proper JSON string encoding.
- Verify linked/CLI HTTP login, wrong/missing/malformed codes, replay, forced issuer
  rollback/retry, restart persistence, spoofed peer headers, shared route caps, factor
  replacement and required-factor policy. Verify actual Chromium form submission and
  reload with JavaScript disabled and Cookie headers removed on both backends.
- Keep legacy policy/secret test scenarios in independent attempt windows; token rollback
  assertions permit the intentional pre-authentication reservation while still comparing
  all other database data. Enrollment and shared Meteor session integration remain open.

## 2026-11-16 Durable login attempt reservations

- Add atomic pre-authentication reservations: five attempts per account, thirty per
  socket peer and three hundred per tenant in 300-second windows starting at the first
  reservation. Count successful attempts too; credential checks do not reset allowances.
- Store hashed account/peer buckets privately in SQLite, retaining limits across
  processes and restarts. Backward clock changes deny reservations; expired buckets
  are removed on successful reservation, bounding stored bucket cardinality to 601.
- Roll back every bucket on denial or write failure. Reject incompatible schema and
  invalid identities/time rather than admitting an uncounted attempt. Register the
  table in the shared adapter without changing account documents.
- Verify linked/CLI concurrency, boundary times, rollback/retry, peer and tenant caps,
  cleanup, separate tenants and live shared-adapter reinstall persistence.
- HTTP login integration and enrollment remain open; callers must reserve using trusted
  server time and the actual socket peer before performing credential verification.

## 2026-11-16 Password and OTP token proofs

- Add unit-owned password/OTP proofs with a 30-second lifetime and single successful
  issuance. Retain credential/policy snapshots and the matched code, never plaintext
  passwords. Recheck current policy, credentials and code before issuing a token.
- Commit token, metadata and replay consumption together. Failed writes roll back;
  competing logins using the same counter have exactly one winner. Bind web/API
  validation to the current password and canonical active factor, including Argon2
  secret-file policy. Observed changes revoke existing credentials permanently.
- Verify both SQLite backends, sixteen concurrent logins, stale account/factor policy,
  forced metadata/counter failures and retry, LDAP fallback and required-factor modes.
  Verify a live shared FerretDB account with Argon2 secret plus OTP without BSON changes.
- Keep HTTP code forms/API routing, failed-attempt limits and enrollment open. The
  existing HTTP password-only routes still deny active or required factors.

## 2026-11-16 Durable OTP replay claims

- Add private per-user/per-factor replay counters. Canonical base32 identity makes
  case/padding aliases share the same boundary. Preserve consumption across token
  logout/expiry and process restart; keep users and changed factors independent.
- Supply a claim statement for the same transaction as token/metadata insertion.
  Stale or duplicate counters violate the counter constraint, requiring rollback of
  the whole token transaction. A missing token cannot consume a counter; failed
  token/metadata/counter writes leave the code available for a valid retry.
- Distinguish unused factors from schema/query errors, NULL values, duplicate records
  and invalid stored negative counters. Validate the private table/cleanup definition.
- Include owned replay storage in the shared adapter and remove it with its physical
  user, while token deletion retains it. Verify 16 concurrent claimants (one success),
  rollback/retry, restart, aliases, isolation and corrupt-state denial on both SQLite
  backends, plus shared FerretDB ownership/cleanup and existing TOTP vectors.
- Keep second-factor proof validation, production token-issuer wiring and enrollment
  open. The replay kernel does not authorize a login by itself.

## 2026-11-16 Portable one-time-code core

- Add SHA1 HOTP/TOTP with explicit big-endian 64-bit counters, preserved leading zeroes
  and 30-second time steps. Support the six-digit Meteor profile and eight-digit RFC
  vectors. Parse bounded ASCII base32 with case-insensitive input, canonical unused
  bits and correct optional padding; clear decoded keys and HMAC working digests.
- Match the full bounded validation window without early success, return its counter,
  and reject matches at/below the caller's replay boundary. A matching used counter
  cannot be rescued by a colliding later counter in the same window. Counter consumption
  still belongs in the upcoming atomic token-issuance integration.
- Verify published RFC HOTP/TOTP SHA1 vectors and independent Python HMAC, including
  binary secrets, padding/case, maximum counters, post-2038 times, window edges and
  malformed inputs in normal/checked Pascal builds.
- Keep active-factor login guarded until replay storage, login proof/issuance and
  enrollment routes are implemented and verified.

## 2026-11-16 Shared account guards for password-only flows

- Centralize shared-account policy at login lookup, token issuance and every web/API
  token validation. Active/unknown factor types and malformed factor metadata cannot
  be bypassed with a password alone. Pending activation without a type remains usable
  when no factor requirement applies.
- Match WeKan's LDAP enable/fallback/explicit opt-out rules rather than treating every
  provider label as a local-password ban. Honor REQUIRE_2FA off/admins/all for password
  accounts, including an account promoted to admin after token issuance.
- Recheck the method, services and admin snapshot in the atomic token insert. A policy
  denial removes observed web/API credentials, so restoring the prior account state
  does not revive them. Preserve all source account metadata.
- Verify checked policy vectors, actual native/CLI password-route denial, durable
  issuance/revocation, admin promotion, live Mongo changes and pending setup. HTTP,
  secret, crypto and session/concurrent-counter tests pass. Update the older session
  fixture to require fresh login after credential revocation.
- This is a guard, not the completed two-factor flow: challenge/enrollment support,
  shared index metadata and Meteor session interoperability remain in TODO.

## 2026-11-16 Argon2 secret policy and token binding

- Keep the default empty-secret Meteor policy and add optional operator-selected binary
  `WELITE_ARGON_SECRET_FILE` input. Read 1–65,536 bytes without trimming; reject missing,
  empty or oversized configured files. Unix reads require a private regular file,
  reject symlinks/FIFOs and validate the opened inode; other targets use file sharing/ACLs.
- Capture a credential binding from the same secret snapshot used to verify a password.
  With a configured Argon2 secret, use a domain-separated HMAC fingerprint; otherwise
  preserve existing SHA256 bindings. Recheck the current binding at token issuance and
  validation, and remove rejected web/API credentials so observed rotation cannot revive
  them after restoration. Never retry an empty secret or bcrypt fallback.
- Verify exact secret bytes and HMAC markers against the official C reference/Python,
  including NUL/high-bit/newline bytes, 64 KiB and malformed/private-file cases. Test
  actual linked/CLI web/API login, rotation between proof and issuance, cross-process
  bearer validation, missing/empty secret denial, durable revocation and bcrypt isolation.
- Live FerretDB account verification preserves BSON; native/CLI HTTP and durable-token
  crypto regressions pass. Secrets and their paths are not stored in account metadata.
  Broader Mongo account/index/session policy remains in TODO.

## 2026-11-16 Legacy Argon2 compatibility

- Add explicit v16 derivation alongside default v19. Include the selected version in
  parameter hashing and use the legacy overwrite rule instead of subsequent-pass XOR.
  Keep the same validation, resource budgets and memory clearing.
- Accept explicit v16 PHC strings and versionless legacy strings (defined as v16).
  Reject unknown versions and mismatched version/tag combinations rather than trying
  both algorithms. Preserve current v19 behavior and Argon2-before-bcrypt selection.
- Compare all d/i/id variants and both versions with the official C reference at
  f57e61e19229e23c4445b85494dbf7c07de721cb, built only as an isolated test oracle.
  Normal/checked tests cover secret/associated data, lanes/passes/memory rounding,
  legacy/versionless credentials and unsupported version denial. Go/RFC v19 tests pass.
- Verify actual explicit-v16/versionless web/API logins on linked/CLI SQLite, including
  bearer validation and unchanged service metadata. Live FerretDB reads preserve BSON
  exactly during verification. Runtime remains pure Pascal with no C library dependency.
- Out-of-band secret policy and broader Mongo session/index integration remain open.

## 2026-11-16 Argon2 v19 credential verification

- Parse Argon2d/i/id PHC v19 strings with canonical unpadded base64, unsigned decimal
  parameters and optional associated data. Reject duplicate/unknown parameters,
  malformed padding/bits, short salt/hash values, unsupported versions and oversized
  records before expensive derivation. Bound structural splitting as well as output.
- Verify Meteor Argon2 objects over the SHA256 plaintext digest and compare tags in
  constant time. Keep Argon2 precedence over bcrypt even when parsing, resource checks
  or verification fails. Preserve credential metadata and existing token binding.
- Add explicit memory/pass/lane/key verification budgets with operator environment
  overrides. Reject rather than reduce stored costs; verify a higher-memory record
  only after raising its configured budget.
- Match Go-generated PHC fixtures in normal/checked builds, including associated data,
  long UTF-8/NUL passwords, malformed/duplicate records and budget changes. Both linked
  and CLI HTTP suites pass actual Argon2 web/API login and token revocation; live
  FerretDB accounts verify without BSON changes. Bcrypt/legacy oracle tests still pass.
- Keep legacy v16/out-of-band secret policy and broader shared session/index integration
  open. New account generation remains Meteor-compatible bcrypt.

## 2026-11-16 Portable Argon2 memory processing

- Implement Argon2 v1.3 d/i/id key derivation: parameter hashing, first-block expansion,
  BlaMka mixing, dependent/independent addresses, cross-lane indexing, subsequent-pass
  XOR and final lane reduction. Process synchronized slices sequentially for portability;
  retain logical lane semantics without requiring OS worker threads.
- Preserve original memory cost in the parameter hash while rounding allocated blocks
  to the required lane/slice multiple. Include secret/associated-data inputs and explicit
  little-endian block conversion. Clear allocated blocks and temporary state on exit.
- Require caller-supplied resource limits and check them before allocation; validate
  minimum memory/salt/key sizes and platform byte-count bounds. Default kernel limits
  cover 64 MiB, 16 passes, 64 lanes and 1 KiB keys without silently reducing parameters.
- Match maintained Go source and all three published RFC 9106 tags in normal and checked
  Pascal builds. Verify memory rounding, address boundaries, multiple lanes/passes,
  binary/Unicode/NUL inputs, a 64 MiB profile, budget denial and graceful allocation failure.
  Underlying BLAKE2b/H' oracle tests pass again.
- Keep PHC credential parsing, verification policy and login integration open; Argon2
  account login remains disabled until those steps are verified.

## 2026-11-16 Portable Argon2 hash foundation

- Implement unkeyed BLAKE2b and Argon2's variable-length H' in Pascal as the hashing
  foundation for shared Argon2 credentials. Use explicit little-endian byte loading/
  output and modulo-64-bit arithmetic, with no native crypto library or assembly.
- Preserve final-block handling for empty, exact-block and partial inputs, and the
  distinct digest-size parameter and length prefix required by H'. Preallocate output
  instead of repeatedly concatenating growing hashes; clear temporary working state.
- Compare BLAKE2b with Python hashlib and H' with the actual maintained Go Argon2 helper,
  using isolated cached source copies and a temporary overlay. Verify normal/checked
  Pascal builds, binary/Unicode/NUL input, input block boundaries and variable outputs
  through 1 KiB. Invalid digest lengths are rejected.
- Keep Argon2 incomplete in TODO: memory-block filling/indexing, credential parsing,
  resource checks and login integration still remain.

## 2026-11-16 Shared-format credentials for new accounts

- Make registration and local admin bootstrap create Meteor services.password bcrypt
  objects by default, using SHA256 plaintext digests, cost 10 and independent random
  salts. Bind the initial session to the complete serialized password object.
- Change `hashpw` output to the same JSON object for direct embedding at
  services.password. Update seed instructions to avoid quoting the object as a string.
  Keep existing PBKDF2 string verification and leave stored legacy records unchanged.
- Verify new registration/bootstrap object shapes and salt independence, long UTF-8
  plaintext, CLI JSON seeding, password-change token revocation and legacy web/API
  logins against an independently generated Python PBKDF2 record. Update the token
  binding test to hash an object credential correctly.
- All HTTP regressions pass on linked SQLite and CLI SQLite, with the CLI build forced
  through portable one-use entropy. Argon2, shared Mongo session/index policy and
  application storage activation remain open.

## 2026-11-16 Portable Meteor bcrypt credentials

- Add a pure Pascal bcrypt kernel with explicit modulo-32-bit Blowfish arithmetic,
  canonical salt/hash parsing, 2a/2b/2y support and constant-time hash comparison.
  Adapt maintained Go crypto expansion/constants with their BSD license retained.
  No platform crypto library or external password service is required at runtime.
- Verify Meteor services.password JSON objects using bcrypt over the SHA256 plaintext
  digest. Retain legacy Welite PBKDF2 verification and add a fresh-salt cost-10 Meteor
  credential generator. Reject malformed/duplicate-key envelopes; a nonempty Argon2
  credential takes precedence and is denied until supported, never falling back to
  potentially stale bcrypt. Existing default account creation is unchanged in this step.
- Verify against the independent Go implementation with normal and checked Pascal
  builds: several costs, versions, Unicode/NUL/72-byte inputs, malformed hashes, long
  Meteor plaintext, fresh salts and legacy credentials. Exercise real web/API logins
  and credential-bound tokens on both SQLite backends, plus byte-preserving reads of
  an actual FerretDB account. Existing HTTP regressions pass.
- Keep Argon2, default shared-format credential creation, Meteor resume-session/index
  policy and application activation open in the interoperability checklist.

## 2026-11-16 Account uniqueness and unambiguous login

- Derive non-primary unique keys from the canonical schema and enforce them in SQL
  model insert/update triggers. Check the fully typed projection so clone sources
  cannot bypass username uniqueness. Preserve BINARY case comparison and nullable
  username behavior; refuse existing duplicates during adapter preflight.
- Use one account lookup for web/API login. Require exactly one matching username,
  counting disabled matches too, then check its enabled state. Direct Mongo duplicates
  can no longer cause an arbitrary first account to be selected.
- Verify duplicate inserts/updates/source clones, NULL/case behavior, four concurrent
  writers, duplicate-source reinstall refusal and recovery, disabled/ambiguous lookup
  denial and record preservation on both SQLite backends. Linked/CLI HTTP application
  regressions and the source-codec/extension tests pass.
- Keep Mongo index provisioning and Meteor account/session compatibility as separate
  integration work; these SQL guards do not introduce a new Mongo uniqueness policy.

## 2026-11-16 Private tokens with FerretDB user views

- Install owned private `login_tokens` and `authmeta` tables alongside document views.
  Replace the invalid foreign key to a user view with explicit token insert/update
  checks; retain the real metadata-to-token foreign key. Refuse unowned or structurally
  changed private objects rather than overwriting them.
- Remove private tokens and metadata after physical user deletion, whether initiated
  by Welite SQL or Mongo. Explicit metadata cleanup also works with foreign keys off
  on the deleting connection. Keep tokens across compatible adapter reinstallation.
- Exercise the actual token issue/validate code against both adapters: restart-safe
  validation, credential changes, missing users, SQL/Mongo deletion and cleanup with
  foreign keys off. Force a Mongo cleanup failure and verify user/token restoration.
  Codec/extension and existing SHA/HMAC/durable-token regression tests also pass.
- These remain Welite private tokens, not Meteor resume tokens. Shared password/session
  compatibility, username uniqueness and application activation are still open.

## 2026-11-16 FerretDB view references and delete cascades

- Generate root foreign-key metadata directly from the canonical schema. Reject SQL
  inserts and reference-column updates that point at missing parent models, including
  typed clone-source inserts. Preserve nullable-reference semantics.
- Reproduce declared root ON DELETE CASCADE chains through writable views: deleting a
  board removes its lanes/lists/cards/comments, with card/checklist descendants removed
  recursively. Embedded children disappear with their owning document. Retain records
  whose references are deliberately not foreign keys in the schema.
- Verify every declared root reference on insert/update against live FerretDB, optional
  NULL references, unrelated-record retention and nested cascades on both backends.
  Force a checklist-item deletion failure and compare every collection's stored SJSON
  before/after to prove rollback of the complete board deletion. Source-codec tests pass.
- These checks govern Welite SQL views; no foreign-key triggers are added to FerretDB's
  physical tables. Account uniqueness/private-token references and other compatibility
  gates remain before application activation.

## 2026-11-16 Writable FerretDB child views

- Generate thirteen child contracts from the canonical SQL schema and install writable
  views for board labels/members/groups/domains, card membership/labels/custom values/
  dependencies, custom-field boards/dropdown items and user emails. Use actual `_id`
  fields and nested paths; correct dependencies to `cardDependencies`.
- Apply one sparse patch per SQL row update, including simultaneous key/value changes.
  Preserve unknown child properties and BSON metadata. Match omitted optional dependency
  types using their defaults; reject duplicate child keys, invalid booleans, missing
  parents and parent reassignment.
- Install root and child views in one transaction, refuse unowned child tables/views,
  and retain custom child-view triggers across reinstallation.
- Verify every child view against live FerretDB on linked and CLI SQLite, SQL/Mongo
  updates in both directions, typed unknown data, failed inserts and ownership refusal.
  Source-codec tests pass again. Cascades, full typed custom-value conversion, shared
  account/file support and application activation remain open.

## 2026-11-16 Typed embedded relation editing

- Add the shared `wl_relation` SQL function for sparse insert/update/delete of embedded
  object and scalar arrays, including nested array paths. Preserve sibling order,
  unmodeled member fields and existing BSON metadata instead of rebuilding arrays
  from flattened SQL rows.
- Validate required values and booleans; reject duplicate keys, missing update/delete
  targets, unknown patch columns and malformed source arrays. Return an SQL error so
  failed statements cannot partially replace documents.
- Verify real FerretDB reads after linked/CLI relation writes, including typed nested
  dates/int64, default values, Unicode scalar keys and byte-exact BSON after denial.
  Re-run the source-codec and TEXT/JSONB tests. Child SQL views, reference constraints
  and application integration remain to be wired before interoperability is complete.

## 2026-11-16 FerretDB root document projections

- Generate eleven root-model specifications from the canonical schema and install
  writable SQL views over actual registered FerretDB collections. Discover physical
  names, create compatible metadata/indexes for missing collections, and refuse
  unowned normalized tables. Preserve physical records, indexes and custom view triggers.
- Apply sparse typed patches, preserving unknown fields, BSON types and numeric bits.
  Map nested attachment parents/WIP settings, booleans, dates and JSON columns; validate
  required values and immutable IDs. Keep clone source metadata separate from child arrays.
- Resolve TEXT/JSONB storage at write time through the host SQLite metadata API, including
  the CLI's restricted trigger environment. Keep installation atomic and repeatable.
- Verify both directions over the Mongo wire against maintained FerretDB source
  984be0e8ee59afe5d19005336b81c76d44c0e695, on linked and CLI SQLite: all roots,
  fresh collections, old TEXT/restart, exact scalar bits, unknown fields and failed-edit rollback.
- Keep this installer outside application startup until child relations, account/file
  compatibility and shared-file policy are complete. Overall interoperability remains open.

## 2026-11-16 Large SQL scripts through the CLI backend

- Remove the per-argument size ceiling before installing the FerretDB model adapter.
  Feed the SQLite shell a private `query.sql` through its structured `-init` filename
  option; user SQL and values never become process arguments. Preserve the caller's
  working directory for relative ATTACH/VACUUM paths.
- Share short temporary-directory allocation with framework uploads. On Unix, reserve
  directories as 0700 and SQL files as 0600; delete script bytes and the directory after
  success, SQL failure or failure to spawn the CLI.
- Preserve control-containing string literals as parenthesized hex-to-TEXT expressions,
  avoiding the shell's physical CRLF normalization and expression-depth limits for many
  newlines. Keep comments and quoted identifiers distinct, and reject shell dot commands
  in SQL input. Replace quadratic CSV field concatenation with a geometrically
  growing byte buffer.
- Verify megabyte inputs/outputs, 2,000 newlines, Unicode and quoted paths, multiline
  defaults, relative ATTACH paths, private modes, structured arguments and failure cleanup,
  plus typed SJSON, entropy, strict paths and existing HTTP/browser regressions.
  Model mapping remains open.

## 2026-11-16 FerretDB typed storage kernel

- Add a Pascal SJSON codec preserving BSON metadata, ordered keys, nested values and
  exact numeric literals. Explicit field hints cover new dates, int32, timestamps,
  binary subtypes and ObjectIDs. Reject malformed JSON/UTF-8/schema, duplicate keys,
  incompatible hints and out-of-range values instead of silently rounding integers.
- Register pure typed-document SQL functions in linked SQLite and expose the same code
  as an optional local CLI extension using the host API table. Failed extension loading
  blocks SQL execution. This does not yet switch application models to FerretDB storage.
- Verify actual FerretDB source encoding/decoding, all its scalar types, reordered arrays,
  Unicode/NUL text and exact double bits (including negative zero), plus transactional
  SQL-view edits of old TEXT/current JSONB records on both backends. Existing SQL, entropy,
  HTTP and no-JS/no-cookie browser workflows pass with the extension loaded.
- Keep the overall interoperability task open: collection/model mappings, shared accounts
  and files, filename policy and live application-level two-way tests remain.

## 2026-11-16 Framework upload scratch paths

- Route the FPC RTL temporary-file hook into atomically reserved short directories
  under the runtime data root. Multipart uploads retain 8.3 names and cannot race
  for a shared CGI temporary filename. A router try/finally explicitly closes and
  removes framework upload bytes and their private directories, including denied
  requests and handler failures; FPC destructors alone do not remove the files.
- Extend the runtime test to verify the framework hook ignores long system paths
  and prefixes. Re-run strict linked/CLI path and multipart HTTP/browser checks.

## 2026-11-16 Short runtime paths and offline data migration

- Store tenant databases under `files/db/wekan.db`, attachment bytes under `attachme`
  and avatars under `avatars`. Persist short domain keys in the reserved registry;
  preserve full names, aliases and IDs in SQLite. Hash full file IDs into short path
  components so case-sensitive IDs remain distinct on case-insensitive filesystems.
- Atomically allocate short temporary directories and skip pre-existing names. Add
  `WELITE_DATA` for selecting the runtime root. Refuse detected legacy layouts.
- Add `releases/pathmove.py`: copy legacy databases/bytes to a fresh verified tree,
  publish only after preparation succeeds and retain the original data unchanged.
- Add strict `WELITE_SHORT_NAMES=1` validation of `SQLITE_ENABLE_8_3_NAMES=2`, including
  actual live WAL/SHM/journal filenames. Every database client must use the same policy.
  Use one CLI initialization argument to retain query execution on SQLite 3.54.1.
- Verify durable domain keys, restart and temp collisions, migrated row/byte retention,
  unsafe migration refusal, attachment upload/download/delete and full HTTP workflows
  with linked and CLI backends. Real retro filesystem verification remains pending.

## 2026-11-16 Optional selected-card and multi-touch dragging

- Activate local vendored InteractJS on editable boards while retaining checkbox and
  arrow controls. Drag one card or its checked-card group to a visible list/lane cell.
- Support disjoint simultaneous pointer selections. Serialize drop requests and refresh
  the single-use counter/MAC from each redirected form before the next queued request.
  Use the explicit form action attribute so action buttons cannot shadow its URL.
- Extend `/board/move` with validated same-board destination cells and atomic append
  of selected cards. Preserve existing session, write permission and token checks.
- Verify target ownership/lane rejection, rollback on SQL failure and replay refusal,
  plus Chromium real-pointer selection dragging and simultaneous two-finger moves with
  cookies absent. Existing JavaScript-disabled browser flows pass independently.
  Physical touch-display and retro-browser verification remains on the platform list.

## 2026-11-16 Fail-closed native and portable entropy

- Remove the weak Random fallback from password salts and authentication tokens.
  Use OS randomness or an explicitly configured private one-use SQLite entropy stock.
- Add `welite entropy random.db [bytes]` for offline provisioning from a supported
  host. Atomic committed deletion prevents concurrent consumers from reusing blocks;
  exhaustion, missing files and database failures refuse to return entropy.
- Withhold linked SQLite RETURNING rows until SQLITE_DONE succeeds, including deferred
  foreign-key commit failures. Add busy timeouts and portable rollback-journal stocks.
- Verify Linux OS randomness and forced OS-less consumption on linked/CLI backends,
  concurrent fresh processes, private-file generation, refusal to overwrite, invalid
  and exhausted stocks, and SQL failures. Target-specific native API verification
  remains in the cross-platform checklist. Full HTTP regressions pass with native RNG;
  all no-JS/no-cookie Chromium flows also pass with OS randomness disabled and a
  fresh stock through CLI SQLite.

## 2026-11-16 Cryptographic tokens, durable binding and trusted proxies

- Replace FNV with SHA-256 token/credential digests and HMAC-SHA-256 action tokens using
  an independent server-only key and unambiguous JSON context. MAC comparisons scan all
  bytes of equal-length values. Legacy weak token records have no acceptance fallback.
- Add supplemental `authmeta` binding and tenant-scoped token digests. Durable API tokens
  survive process restart, reject copied databases/credential changes, and revoke on a
  detected credential mismatch. Web tokens used in API calls retain client/idle checks.
- Ignore forwarded IP headers by default. `WELITE_TRUSTED_PROXIES` lists exact proxy IPs;
  validation walks the forwarded chain from the nearest trusted hop and normalizes IPs.
- Verified SHA/HMAC against independent Python/RFC 4231 vectors, source-wide weak-hash
  guards, proxy spoof/chain cases, fresh-process persistence and credential/tenant binding,
  plus live MAC tamper/client checks and all no-JS/no-cookie browser flows on both backends.
- Existing sessions require fresh sign-in after the digest change. Portable entropy is
  still tracked separately because the previous non-Unix `Random` fallback remains.

## 2026-11-16 Disabled-account revocation and session integrity

- Refuse disabled accounts at web/API sign-in and every token lookup. Disabling through
  People revokes durable tokens in the same transaction as the flag; re-enable keeps those
  tokens revoked. Login token persistence failures return an error instead of false success.
- Bind web metadata to the exact database, persisted user/username and password-hash
  marker; failed validation returns an empty identity. JSON metadata preserves Unicode and
  delimiter characters, and fresh login nonces replace username/time-derived session IDs.
- Lock metadata validation/counter consumption so concurrent submissions cannot reuse a
  mutation token or overwrite a newer counter. Enforce a 30-minute idle timeout (override
  `WELITE_SESSION_IDLE` in seconds), revoking expired web tokens; compare timestamps in UTC.
- Verified disabled login/live-token denial, actual panel revocation/re-enable, fresh login
  and forced persistence failures over HTTP. Native tests cover copied DB/token IDs,
  credential/client binding, empty failure identity, 16 competing token consumers and idle
  expiry with both SQLite backends.
- The audit also identified remaining FNV hashes/MACs, retro entropy fallback and API
  credential/tenant/proxy binding work. These remain explicit TODOs; this step does not
  claim to finish cryptographic or all-platform authentication hardening.

## 2026-11-16 Validate API relation IDs and author attribution

- Validate card label/member/assignee collections before creation or edits. Labels must
  belong to the board; user targets must be enabled active board members. Arrays and
  comma-separated strings support deduplication and explicit clearing.
- Apply card text/relations in one transaction and report write failures. Invalid mixed
  collections or SQL errors leave both existing cards and attempted new cards unchanged.
- Validate path-based member/assignee additions too; deletion remains available to remove
  stale associations. Ordinary editors can attribute cards/comments to themselves; tenant
  admins may explicitly attribute them to an enabled member of the same board.
- Reject malformed/non-object JSON before API writes. Verified foreign/missing/disabled/
  inactive targets, author forgery, clear/dedup formats, malformed JSON and forced SQL
  failures against both SQLite backends. Disabled-login/session audit remains in TODO.

## 2026-11-16 Deep selected-item cloning

- Enable Clone for selected cards, lists and swimlanes. Coalesce overlapping selections,
  copy their content/descendants, and remap list/lane/parent/checklist/comment/cover and
  internal dependency IDs while retaining shared board labels, fields and external targets.
- Append copied items deterministically, assign new card numbers, and record clone events
  under the acting user. Historical activities stay with the original entities.
- Copy filesystem attachment bytes before one database transaction; missing files,
  unsupported storage backends or SQL failures remove prepared copies and leave original
  rows/bytes unchanged. Existing filesystem targets are never deliberately overwritten.
- Initialize UTF-8 conversion explicitly: the host's unset Pascal codepage was turning
  non-ASCII JSON strings into question marks. Cloning/import regressions now pin Unicode
  fidelity, with embedded NUL text preserved through SQL hex literals when needed.
- Verified mixed/card/list/swimlane clone variants, child IDs, shared references, covers,
  original row preservation, byte copies, replay rejection and file/SQL rollback. HTTP and
  Chromium Clone workflows pass with JS/cookies disabled on both SQLite backends.

## 2026-11-16 Selected-item editing, deletion, clearing and export

- Enable selected-item Edit/Save forms for swimlane/list/card titles and colors, plus card
  descriptions. Validate the complete form before one transactional update; failed SQL
  rolls back all selected edits.
- Add explicit Delete confirmation, then remove selected containers, descendant cards,
  child records, activities and attachment metadata transactionally. Unlink filesystem
  attachment bytes only after commit, so rollback never removes live attachment content.
- Add Clear (including stale selections) and `select.jsn` export of selected entities,
  related records and base64 filesystem attachment content. Account/token data is excluded.
- Read-only downloads retain the visible form's token, allowing the next no-JS action;
  mutations still consume it. Mixed-case selection names now use the same ownership policy
  as movement, closing an authorization/selection parsing mismatch.
- Verified HTTP data/bytes, descendant cleanup, bad fields and forced edit/delete failures,
  plus Chromium Edit/Save/Export/Clear/Delete workflows with JS/cookies disabled on both
  SQLite backends. Deep Clone remains a separate unfinished TODO and stays hidden.

## 2026-11-16 Atomic, validated Designer imports

- Share page/widget validation and span rules between forms and imports. Decode and
  validate all content before replacing existing pages, then execute one transaction.
- ZIP imports validate every page, duplicate URLs, entry names and the manifest before
  committing the whole bundle. A malformed page or SQL error leaves every old page intact;
  ZIP entry streams never fall back to filesystem extraction.
- Add working no-JS upload/export forms and authenticated raw JSON imports using the
  same action token in `X-Welite-Action`, `X-Welite-Counter`, `X-Welite-Hash` headers.
- Export disabled pages too; use `page.wlp`, `pages.zip`, and numbered DOS 8.3 bundle entries.
- Verified invalid models, traversal/duplicate/manifest errors, token replay and forced SQL
  failures (including failure on the second ZIP page) without database changes. JSON/ZIP
  browser upload/download and round trips pass with JS/cookies disabled on both backends.

## 2026-11-16 Render Designer spans and cell ordering

- Render row/column spans once in published and editor grids, suppressing covered cells
  and using the same logical rectangles for LTR/RTL. Reject overlapping spans during
  widget save/move and inconsistent spans among widgets sharing an anchor cell.
- Add Sort up/down buttons that reorder widgets inside their cell transactionally,
  normalizing sort positions so tied values also have deterministic ordering.
- Emit required attributes and visible required markers for input widgets. Browsers
  without native constraint validation still show the marker; endpoints retain their
  own validation responsibilities.
- Honor explicit page direction and avoid double-mirroring in modern browsers by fixing
  the grid's physical direction while retaining per-cell text direction.
- Verified HTTP span/overlap/required/sort/direction cases and Chromium physical RTL,
  spanning cells and sort-button submissions with JS/cookies disabled on both backends.

## 2026-11-16 Separate Global Admin and domain administration

- Reserve the central domain registry for administrators authenticated in `data/admin`;
  administrators of `local` and served domains retain only their own People/Designer panels.
  Navigation and role labels now distinguish Global Admin from Domain Global Admin.
- Add local `welite initadmin <username>` bootstrap using `WELITE_ADMIN_PASSWORD`, refusing
  repeat initialization. Public registration never creates accounts in the reserved tenant.
- Provision new registered domains explicitly, applying the portable schema transactionally
  even when the registry DB already exists. Reject reserved/malformed domain names and
  match loopback hosts exactly instead of accepting attacker-controlled substrings.
- Verified local bootstrap, tenant/session separation, domain creation, disable/enable,
  malformed names and spoofed loopback hosts against both linked and CLI SQLite servers.
  Operational instructions are in `docs/admin.md`.

## 2026-11-16 Verify fresh linked and CLI server installations

- Keep SQL beginning with `--` comments from being parsed as SQLite command-line options;
  this fixes automatic schema provisioning and first registration on the CLI backend.
- Added the leading-comment regression and a `WELITE_DB_CLI=1` HTTP/browser test mode.
  The valid-card ownership assertion now follows the card's actual list after UI movement.
- Verified fresh linked and CLI installations through registration, Designer page/widget
  forms, board rendering/movement/minimap and 29 rejected API ownership attempts. Both
  Chromium runs disable JavaScript and cookies; all accumulated Pascal DB/move/role tests pass.

## 2026-11-16 Enforce API resource ownership

- Added a shared child-resource chain check after board authorization: swimlane/list/card,
  checklist/item/comment and custom-field IDs must belong to the board and parents named
  in the route, including when the caller is a site administrator.
- Validate card/attachment upload parents before writes. Board-scoped list/swimlane card
  queries, counts and deletes also constrain boardId, protecting against inconsistent
  legacy child rows.
- Verified 29 forged-resource requests across endpoint families return rejection without
  any database change, while the valid card remains readable. Added source-wide guard
  coverage so another child endpoint cannot silently omit ownership checks.
- Body label/member/assignee/author validation and disabled-login/session behavior remain
  explicit follow-up steps in TODO.

## 2026-11-16 Board minimap and coordinate navigation

- Added a top-right, server-rendered minimap with occupied/empty markers, a yellow
  current position and X/Y coordinates. Each cell is a session-preserving navigation link.
- Board pages default to one list in one swimlane for small-screen/retro use; view arrows
  change that window and View all restores the full-board selection surface.
- Clamp coordinates to existing rows/columns and preserve the viewport on form submission.
- Verified map links, occupancy changes after moves, highlight, out-of-range coordinates
  and all-items view. Chromium tests pass at widths 320/768/1920 with no horizontal
  overflow in the fixture, with JavaScript and cookies disabled. Retro devices still
  require the platform-specific checks listed in TODO.

## 2026-11-16 Authorized board views and no-JS card movement

- Added real board links on the home page and registered Designer board/board-list
  dataviews. Board pages render active swimlanes, lists and cards with escaped text.
- Full editors receive one selection form with board ID, action token, return path and
  shared arrow controls. Other viewers see board data without mutation controls.
- Scope neighbor/card-list queries to the board and swimlane, include legacy shared
  lists, and deduplicate repeated selections. RTL board pages reverse list columns.
- Verified HTTP visibility/controls and Chromium selection-to-right-arrow card movement
  with JavaScript and cookies disabled, including the resulting persisted list ID.
- Unfinished action buttons remain hidden until their handlers are implemented. Minimap,
  responsive retro color verification and optional drag/drop remain separate TODO steps.

## 2026-11-16 Shared board permissions and move selection isolation

- Added shared board read/write checks used by UI visibility, move authorization and
  API board guards. Private boards require active membership; full-board mutations
  exclude read-only, comment-only, assignment-limited and worker roles.
- Move requests require a validated session and an explicit board; every selected card,
  list and swimlane must exist, be active and belong to that board before any mutation.
- Restrict move return URLs to local paths and prevent anonymous home-page disclosure
  of private board titles. Unknown/archived boards and disabled admins cannot write.
- Verified both SQLite backends against a role/selection/redirect matrix and live API
  editor/read-only/comment-only requests. Separate API child-ID scoping remains in TODO.

## 2026-11-16 Reliable CLI SQLite results and errors

- Use FreePascal's process runner to drain stdout/stderr while SQLite runs and check
  its exit code. Syntax, constraint and foreign-key failures now return false.
- Use SQLite CSV output instead of splitting on pipes/newlines; preserve quoted commas,
  pipes, quotes, UTF-8 and embedded CRLF/LF while retaining empty/NULL text semantics.
- Verified both SQLite backends with executable Pascal text/error regressions and a
  5,000-row result larger than pipe capacity. Existing move and Designer HTTP tests pass.
- Reference: SQLite CLI output modes (`https://www.sqlite.org/cli.html`) and the
  FreePascal `TProcess`/`RunCommand` implementation in the installed FCL sources.

## 2026-11-16 Working Designer widget editor

- Added full no-JS widget forms and persisted creation, updates and deletion, with
  administrator gates, matching action tokens and session-preserving editor redirects.
- Validate widget types, JSON options, finite sort values, colors, local targets and
  row/column/span bounds; reject moving a widget between unrelated pages.
- Move controls derive the owning page from the widget and clamp to its column and row
  limits. Select widgets render escaped option labels/values and the selected value.
- Verified widget operations, negative inputs and movement bounds over HTTP and through
  Chromium with JavaScript and cookies disabled. Recorded separate remaining work for
  published spans/required inputs, cell-sort arrows, import validation and CLI DB fidelity.

## 2026-11-16 Working Designer page management

- Added page listing, creation, editing by ID (including disabled pages), enable/disable
  and deletion with cascading widget removal, using plain forms and action tokens.
- Provision Designer tables on first administrator access without replacing existing
  pages; schema statements are idempotent. `WELITE_DESIGNER` overrides `src/designer.sql`.
- Validate local URLs, reserved routes, columns, document type, direction and access role;
  reject duplicate URLs and column changes that would hide widgets. Published admin pages
  now require the actual administrator role; invalid sessions cannot retain page access.
- Verified page workflows, invalid inputs, authorization and deletion over HTTP, plus
  Chromium form create/edit/disable/enable/delete with JavaScript and cookies disabled.

## 2026-11-16 Require administrator permissions throughout Designer

- Guarded every Designer listing, editor, import and export endpoint with the shared
  tenant-local administrator gate. Mutations also require their action token.
- The gate now checks session validation's Boolean result, so revoked tokens and wrong
  client bindings cannot reuse residual session fields. Disabled users cannot administer.
- Verified all eight endpoints over HTTP with no cookies: anonymous, normal user,
  invalid session, mismatched client, administrator, missing action token, demotion,
  disabled account and revoked token cases (`tests/admin.py`).
- Recorded the remaining distinction between reserved-host Global Admin domain management
  and tenant-local administration in `TODO.md`; this step only secures Designer access.

## 2026-11-16 Move lists across swimlanes

- Implemented up/down list movement to adjacent active swimlanes on the same board,
  appending after existing lists and moving all list cards, including archived cards.
- List/card updates share one transaction in both SQLite backends. Boundary, archived,
  missing and legacy lists remain unchanged; other-board cards cannot be reparented.
- Verified executable Pascal regressions with `tests/movelist.py`, using the canonical
  schema and both linked and CLI SQLite backends, including multi-list movement.

## 2026-11-16 Implementation audit and remaining steps

- Added a sequential, testable implementation checklist to `TODO.md`, preserving the
  original design requirements and distinguishing existing code from remaining work.
- Confirmed password hashing already exists; identified unfinished board rendering,
  Designer handlers/permissions, move actions, minimap and progressive enhancement.
- Removed the duplicate repository instruction file; parent repository instructions
  apply here, while the existing build layout and DOS 8.3 rules remain documented below.

## 2026-06-25 Local tenant, registration / Global Admin, Admin Panel, build layout

First-run usability: browsing `http://localhost:5500/` used to answer `404 Unknown domain`
because `localhost` matched no registered domain. Added a built-in tenant, an account/registration
flow, a Global Admin Panel, and reorganized the build output. Verified on FreePascal 3.2.3 (aarch64).

- **Built-in `local` tenant** (`wltenant`): loopback hosts (`localhost`, `127.0.0.1`, `::1`) now
  resolve to a `local` tenant stored at `data/local/` (`db/data.db`, `files/attachments`,
  `files/avatars`), auto-provisioned on first request from `src/schema.sql` (override with
  `WELITE_SCHEMA`). The reserved `admin` registry dir is also created up front so a fresh checkout
  just works; unknown domains still 404 with no fallback.
- **Registration + first-user Global Admin** (`wlhttp.lpr`): `GET /` redirects to `/sign-in` when
  the tenant has no users; new `/register` page (no-JS/no-cookie) creates an account, the **first**
  account in a tenant becomes the Global Admin (`users.isAdmin=1`) and the rest are Normal users.
  Sign-in/home pages cross-link to register; passwords hashed via the existing PBKDF2 path.
- **Global Admin Panel** (new `wladmin` unit): gated to `users.isAdmin=1` (404/redirect/403 as
  appropriate) with three sections — **Domains** (registry add / enable / disable, via new
  `wlregist.RegistryListDomains`), **Designer** (links to the existing `/designer`), and **People**
  (promote/demote Global Admin, enable/disable login; cannot self-demote or self-lock-out). Same
  action-token + PRG contract as the rest of the app.
- **Build output layout** (`build.sh`/`build.bat`/`build.ami`): each target now builds into
  `build/arch/<code>/` (executable + `.o`/`.ppu`/link intermediates via `fpc -FU -FE`), then copies
  the executable to `build/bin/w<code>.exe` — a `w` prefix plus a ≤7-char platform code
  (`wlinx64.exe`, `wdos.exe`, `wami68k.exe`, …) so every path component stays ≤8 chars and the
  binaries are unique in one directory. "Build current platform" → `build/bin/wcurrent.exe`.
- **Cross-compiler installer** (`build.sh` menu option 4, Ubuntu/Debian amd64/arm64): apt can't
  provide FPC cross-compilers (none packaged, `fpc-source` is stripped of the build Makefiles,
  exotic OSes have no Ubuntu binutils), so this uses
  [fpcupdeluxe](https://github.com/LongDirtyAnimAlf/fpcupdeluxe). Preferred path: apt-install
  Lazarus (`lazbuild` + nogui LCL), build fpcupdeluxe's real headless console tool `fpclazup`
  (`LCLWidgetType=nogui`, forced to the host CPU/OS), then run it to build the FPC compiler + cross
  compiler/binutils per target — Amiga/AROS/MorphOS/Haiku/macOS as well as Linux/Windows/DOS — and
  point the session `FPC` at the result. Getting this working on Ubuntu 26.04 needed several
  pieces, all handled automatically: seed the bootstrap compiler from the system FPC; `--disablejobs`
  (the parallel RTL build races); `--fpcVersion=fixes-3.2` (FPC 3.2.2 doesn't link on glibc ≥2.34,
  which removed `__libc_csu_init/_fini`); `--only=FPC` (skip Lazarus/LCLCross); and treat "a working
  `fpc` binary exists" as success rather than fpclazup's exit code. `do_build` also exports
  `PPC_CONFIG_PATH` next to the chosen `FPC` so the fpcupdeluxe `fpc.cfg`/units are used (the static
  compiler otherwise falls back to the system `/etc/fpc.cfg`). If the build path can't be set up it
  falls back to launching the fpcupdeluxe GUI. The install dir is kept outside the repo
  (default `~/fpcupdeluxe`); fpcupdeluxe derives its basedir from the working dir and aborts if that
  is inside another git repo. Verbose log to `build/log/xtools.log`, per-target pass/fail.
- **Cross-target sweep + per-target flags**: swept all 18 cross targets (install cross FPC, then
  cross-build welite) on an aarch64 host. Working there: `x86_64-linux`, `arm-linux`, `i386-win32`,
  `x86_64-win64` (plus native `aarch64-linux`); the rest fail because fpcupdeluxe ships no
  aarch64-host cross-binutils/libs for them (they work from an x86_64 host). welite's default build
  links `libsqlite3`, which can't be cross-linked, so every non-Windows `PLATFORMS` entry now carries
  `-dWLDB_CLI` (external `sqlite3`, links nothing); Windows keeps the linked default (runtime DLL).
  armhf/armv7's hard-float flags clash with fpcupdeluxe's soft-float arm RTL ("different FPU mode").
  Each `PLATFORMS` row is annotated with its host requirement; "Build for current platform" still
  builds the native linked-SQLite default.
- **`CLAUDE.md`**: documents the DOS 8.3 filename rule (≤8-char names, ≤3-char extensions, safe
  charset, tooling exceptions) with an audit snippet, plus the build-output layout. Audited the
  tracked tree: zero 8.3 violations outside host tooling (`.gitignore`, `.tx/`).

## 2026-06-25 WeKan-Lite — `welite` rename, DOS 8.3 names, build scripts

Renamed the repo/binary to `welite` and made the whole tree DOS 8.3-safe (≤8-char names,
≤3-char extensions, one dot) so the sources copy onto a FAT filesystem and compile there.

- Added cross-platform build scripts at the repo root — `build.sh` (bash), `build.bat`
  (cmd.exe), `build.ami` (AmigaDOS) — each a 4-item menu (current platform / all / select /
  quit) that builds `src/wlhttp.lpr` with FreePascal for Linux amd64/arm64/armhf/armv7/s390x/
  ppc/ppc64le, macOS arm64, Windows x86/amd64, DOS (go32v2), Haiku, Amiga m68k, AmigaOS 4.1 PPC,
  MorphOS, and AROS x86/amd64/arm64/m68k/ppc. Output to `build/` (gitignored).
- Rebrand `wekanlite` → `welite`: binary name (also fixes its own 8.3 overflow, 9→6 chars),
  env vars `WEKANLITE_*` → `WELITE_*`, repo URL, `.gitignore`, and the designer export JSON keys
  (`welite_page` / `welite_pages`). The human product name **WeKan-Lite** is unchanged.
- 8.3 source renames (FPC unit name = filename): `wlbrowser`→`wlbrowse`, `wldesigner`→`wldesign`,
  `wlenhance`→`wlenhanc`, `wlpassword`→`wlpasswd`, `wlregistry`→`wlregist`,
  `designer-schema.sql`→`designer.sql`; designer export ext `.wlpage`→`.wlp`, zip index
  `manifest.json`→`manifest.jsn`; the glue script `wl-multidrag.js`→`wlmdrag.js`.
- 8.3 docs: `architecture`→`arch`, `sqlite-access-decision`→`sqlite`, `move-component`→`move`,
  `progressive-enhancement`→`enhance`, `static-assets`→`static`, `schema-decision`→`schema`,
  `web-stack-decision`→`webstack`; `CHANGELOG.md`→`CHANGES.md`; dirs `docs/multidrag`→`docs/mdrag`,
  `docs/roundcard`→`docs/round` (`.html`→`.htm`, `round-blue.gif`→`rndblue.gif`).
- 8.3 helper scripts: `genassets.py`→`genasset.py`, `convert-languages.py`→`convlang.py`,
  `changelog.sh`→`chglog.sh`, `releases/translations/`→`releases/xlate/`
  (`push-translation.sh`→`txpush.sh`, etc.).
- 8.3 translations: `i18n/languages.json`→`i18n/langs.jsn`; all 154 `i18n/data/<tag>.i18n.json`
  → `<tag>.jsn` (`ca@valencia`→`cavalenc.jsn`); updated the import index, `.tx/config`, and the
  `.jsn` MIME mapping in `wlstatic`.
- 8.3 static assets: `public/windows11/`→`public/win11/` (tiles renumbered `w001..w080`),
  `public/font/notification/`→`.../notif/`, `wekan.html`→`wekan.htm`,
  `interact-bottom.js`→`interbot.js`, `site.webmanifest.default`→`manifest.def`, and ~120
  favicon/PWA icons given short names; `manifest.def` (the PWA manifest) rewritten to match.
- Verified on FreePascal 3.2.3 (aarch64): builds clean, repo-wide 8.3 check passes, and the
  server serves the renamed URLs (`/i18n/langs.jsn`, `/i18n/data/en.jsn`, `/win11/w001.png`,
  `/js/interbot.js`, `/manifest.def`). DOS cross-compile additionally needs the FPC i386/go32v2
  cross build installed.

## 2026-06-25 WeKan-Lite — minimal `welite` repo

Split WeKan-Lite into its own minimal repo, https://github.com/wekan/welite (only the
required files), out of the old `wami2` tree where it lived under `freepascal/`.

- Moved the `freepascal/` contents to the repo root: FreePascal units, `wlhttp.lpr`, and the
  `*.sql` schemas now live in `src/`; design docs in `docs/`; static assets in `public/`.
- Split translations into their own tree: `public/i18n/` → `i18n/data/`, and
  `public/langs.jsn` → `i18n/langs.jsn`. `wlstatic` now serves `i18n/` as a second
  static root mounted at `/i18n` (`StaticAddRoot`), and `releases/genasset.py` embeds both the
  `public/` and `i18n/` trees, so translation URLs stay stable in disk and single-binary builds.
- Moved the build/release helper scripts under `releases/`: `genasset.py` (embed
  `public/` + `i18n/`) and `convlang.py` (regenerate `i18n/langs.jsn` from the
  sibling `../wekan` repo's `imports/i18n/languages.js`).
- Updated every cross-reference path to the new layout: `README.md`, `docs/*.md`, the FPC unit
  comments, `.tx/config` (`i18n/data/<lang>.jsn`), and the helper scripts' defaults.
- Refreshed `.gitignore` for the new binary name (`/welite`), the runtime `/data/` tree, and
  the generated embed artifacts (`src/wlassets.pas`, `src/wlpublic.{rc,res}`, `*.o` / `*.ppu`).
- Verified on FreePascal 3.2.3 (aarch64): the tree builds, and the server serves both roots —
  `/robots.txt` (public) and `/i18n/langs.jsn` + `/i18n/data/en.jsn` (translations).

## 2026-06-25 WeKan-Lite FreePascal — v0.1

First skeleton of the FreePascal backend. Compiles and links on FreePascal 3.2.3 (aarch64),
both the linked-SQLite and `-dWLDB_CLI` backends; the server runs, resolves tenants by Host,
and renders a board page from SQLite.

### Updates

- Reorganized the tree: design docs live in `freepascal/docs/`, the FreePascal code and
  `schema.sql` / `designer.sql` / `README.md` at `freepascal/`, and the [`wami/`](https://github.com/wekan/wami), [`omi/`](https://github.com/wekan/omi),
  [`tcl-tk-kanban/`](https://github.com/wekan/tcl-tk-kanban), [`minio-metadata/`](https://github.com/wekan/minio-metadata) prototypes alongside them.
- Updated every cross-reference path to match the new layout — `README.md` (docs → `docs/`,
  prototypes → siblings), `docs/*.md` (co-located docs lose `../`, prototypes/`schema.sql`
  keep `../`), and code comments (prototypes → siblings, design docs → `docs/`).
- Verified the whole unit set still builds on FreePascal 3.2.3 after the move.
- Documented SQLite on Amiga/retro targets (`docs/sqlite.md`): FreePascal
  bundles no SQLite (its `sqlite3` unit is only bindings); Amiga/MorphOS/AROS have none, so
  statically link the official amalgamation (no Aminet port needed), with retro build notes.

### Features

- Architecture & stack (`wlhttp.lpr`, `docs/arch.md`): `fphttpapp` + `httproute`
  (RTL-only, no C deps), tenant → auth → endpoint request lifecycle, HTML 3.2 baseline +
  HTML 4 enhancement tiers.
- Multitenancy (`wltenant.pas`, `wlregist.pas`, `docs/goals.md`): one binary serves many
  domains; `Host:` → `data/domains/<domain>/db/data.db` (unknown host → 404, no fallback);
  reserved `data/admin/` Global Admin tenant + per-domain Domain Global Admin; central TLS
  certs in `data/certs/<host>/`; per-operation scratch in `data/temp/YYYY-MM-DD_MM-SS_COUNTER/`.
- Authentication (`wlauth.pas`): no-cookie / no-JS sessions (session id in URL + hidden fields)
  with replay- and context-bound per-action tokens and idle timeout, persisted to
  `schema.sql` `login_tokens`.
- Database (`wldb.pas`, `docs/sqlite.md`): SQLite behind one interface — linked
  SQLite (default single binary) or the external `sqlite3` CLI (`-dWLDB_CLI` bootstrap).
- Schema & import (`schema.sql`, `docs/schema.md`): canonical 24-table schema;
  Kanboard SQLite (incl. BigBoard) and Meteor WeKan Mongo data imported into it.
- Designer (`wldesign.pas`, `designer.sql`, `docs/designer.md`): data-driven pages
  (page + widgets) with a no-JS/no-cookie form editor, custom URLs, seeded editable built-ins,
  LTR/RTL mirrored from one definition, and import/export (`.wlp` JSON, all pages as `.zip`).
- Table component (`wldesign.pas`): reusable no-JS data table — search, "Page n / m"
  pagination, column-visibility chooser, click-a-cell-to-edit — all stateless in the URL.
- Colors & theming (`wlcolors.pas`, `docs/theming.md`): WeKan named colors or any hex on any
  element; selectable picker components (hex / named / swatches / native wheel / web-safe grid);
  imported Trello/Kanboard palettes mapped to WeKan colors.
- Vector graphics (`wlvector.pas`): Red Strings render as SVG (modern/NetSurf), VML (old IE),
  or ASCII arrows (IBrowse/Dillo/Lynx).
- Progressive enhancement (`wlenhanc.pas`, `docs/enhance.md`): no-JS form
  baseline always works; MultiDrag (from [`wami/public/multidrag`](https://github.com/wekan/wami/tree/main/public/multidrag)) auto-activates with JS+touch
  to drag many cards at once on a big touch screen, driving the same endpoints.
- Combined move component (`wlmove.pas`, `docs/move.md`): one no-JS arrows keypad
  (▲◀▼▶) moves all selected swimlanes/lists/cards via `POST /board/move` (reorder/relocate over
  `sort` / `listId` / `swimlaneId`), modeled on the combined [`tcl-tk-kanban/kanban.go`](https://github.com/wekan/tcl-tk-kanban/blob/main/kanban.go).
- Static assets (`wlstatic.pas`, `docs/static.md`): serve `public/` at a configurable URL
  (default '/'), plus the `i18n/` translations tree at `/i18n` (`i18n/langs.jsn` +
  `i18n/data/`); embedded in the binary (`-dWLEMBED`, FPC resources via `releases/genasset.py`)
  or from disk; `releases/convlang.py` regenerates `i18n/langs.jsn`.
- REST API (`wlapi.pas`, `docs/api.md`): subset of `public/api/wekan.yml` with Bearer-token auth
  (`POST /users/login` + `Authorization: Bearer`), so WeKan's Python CLI `api.py` works unchanged
  — verified login → board/swimlanes/lists → createlist → addcard → cardsbyswimlane on FPC 3.2.3.
- REST API — card editing & counts (`wlapi.pas`): `PUT .../cards/:cardId`
  (title/description/color, and `labelIds` → `card_labels`), `GET .../lists/:listId/cards`, and
  `.../cards_count` / board `.../cards_count`. Verified via api.py `editcard` / `editcardcolor`
  / `get_list_cards_count` / `get_board_cards_count`.
- REST API — board title & copy (`wlapi.pas`): `PUT .../boards/:boardId/title`;
  `POST .../boards/:boardId/copy` structural deep copy (board + members + swimlanes + lists +
  cards, ids remapped). Verified via api.py `editboardtitle` / `copyboard`.
- REST API — board labels (`wlapi.pas`): `PUT .../boards/:boardId/labels` creates a label
  (nested `{label:{color,name}}` body) → `board_labels`; adding a label to a card already works
  via the card `PUT labelIds`. Verified via api.py `createlabel`.
- REST API — checklists (`wlapi.pas`): `GET`/`POST .../cards/:cardId/checklists`,
  `GET .../checklists/:checklistId` (with items), `POST .../checklists/:checklistId/items`.
  Verified via api.py `addchecklist` (title + items) and `checklistid`.
- REST API — card comments (`wlapi.pas`): `GET`/`POST .../cards/:cardId/comments`,
  `GET`/`DELETE .../comments/:commentId` → `card_comments`. Verified: post comment → `{_id}`,
  list returns it.
- REST API — create swimlane + delete operations (`wlapi.pas`): `POST .../swimlanes`, and
  `DELETE` board / swimlane / list / card. Children cascade via FK (board→swimlanes/lists/cards
  →card children; list/swimlane remove their cards first). Verified: delete card removed its
  comment, delete board removed its lists+cards.
- REST API — card members & assignees (`wlapi.pas`): `POST`/`DELETE .../cards/:cardId/members/:member`
  and `.../assignees/:assignee` → `card_members` / `card_assignees`; the card JSON now includes
  `members` and `assignees`. Verified: add/remove reflected in the returned card.
- REST API — custom fields (`wlapi.pas`): `GET`/`POST .../boards/:boardId/custom-fields`,
  `GET .../custom-fields/:customField`, and `POST .../cards/:cardId/customFields/:customField`
  (set card value → `card_custom_field_values`). Verified via curl: create → list → get → set
  value. (api.py's own `addcustomfieldtoboard` has a `json.loads('')` bug on empty settings.)
- REST API — card JSON now includes `customFields` (`[{_id,value}]`) alongside `labelIds`,
  `members`, `assignees`. Verified: getcard returns the set custom-field value.
- REST API — attachments (`wlapi.pas`, new `attachments` table in `schema.sql`): `POST
  /api/attachment/upload` (JSON + base64), `GET .../download/:id`, `.../info/:id`,
  `DELETE .../delete/:id`, and `GET /api/boards/:boardId/attachments`. Bytes are stored on disk
  in `data/domains/<domain>/files/attachments/<id>` (`storageBackend: filesystem`). Verified
  end-to-end via api.py: upload → info → download (base64 round-trip) → list → delete (row + file
  removed).
- REST API — list card attachments (`wlapi.pas`): `GET /api/attachment/list/:b/:s/:l/:cardId`
  returns `{success, attachments:[{attachmentId,fileName,fileType,fileSize,…}]}`. Verified via
  api.py `listcardattachments`.
- REST API — checklist items (`wlapi.pas`): `GET`/`PUT`/`DELETE
  .../checklists/:checklistId/items/:item`; PUT toggles `isFinished` and/or edits the title.
  Verified: get (false) → toggle (true) → delete.
- REST API — card archive (`wlapi.pas`): `POST .../cards/:cardId/archive` sets `archived=1`
  (+`archivedAt`); body `isArchive=false` unarchives. Verified: archive → 1, unarchive → 0.

### Security

- Password hashing (`wlpasswd.pas`): real PBKDF2-HMAC-SHA1 (RTL-only, salt from
  `/dev/urandom`) replaces the placeholder "any non-empty password". The stored hash lives in
  `users.services_json.password`; web sign-in and API `POST /users/login` both verify it, and
  accounts without a real hash can't be logged into. Seed/set with `welite hashpw <plain>`.
  Verified: correct password → token, wrong/empty → 401.
- Authorization (`wlapi.pas` `ApiAuthBoard`): board-scoped API endpoints now require the token's
  user to be an active `board_members` row (writes blocked for `isReadOnly`); public boards are
  read-only to non-members; site admins (`users.isAdmin`) bypass; `/api/users` is admin-only,
  `/api/users/:id/boards` self-or-admin. Verified: member read private → 200, outsider → 403,
  outsider write (even public) → 403, public read → 200.

### Fixes

- `wldesign.pas`: replaced an SQL-style `--` comment inside a Pascal record (compile error
  "END expected but - found") with a `//` comment.
- `wldesign.pas` zip import: `TUnZipper.UnZipAllFiles(stream)` is not available in
  FreePascal 3.2.x — spool the uploaded archive into a per-operation `data/temp/` dir and unzip
  via `UnZipper.FileName`, removing the dir afterwards.
- `docs/contract.md`: reverted a path-rewrite false positive — the prose "([wami](https://github.com/wekan/wami)/[omi](https://github.com/wekan/omi))
  reimplementation" was turned into a `../wami/omi` path and is now restored.
- `wldb.pas`: `journal_mode` is now `DELETE` under `{$IF DEFINED(AMIGA) or MORPHOS or AROS}`
  (WAL needs shared-memory/mmap that classic Amiga filesystems lack), WAL elsewhere.
- `wlhttp.lpr`: call `Randomize` at startup — without it `NewId` (api/designer) produced the
  same id sequence on every run, so restarts collided on board/list/card ids.
- `wlhttp.lpr`: dropped `cmem` — FPC's `hmac` unit (used by password hashing) corrupts the heap
  under `cmem` ("free(): invalid pointer"); the default FPC memory manager is already
  thread-safe, so `cmem` was unnecessary.
- `wldb.pas` (CLI backend): pass `-cmd "PRAGMA foreign_keys=ON"` to `sqlite3` so `ON DELETE
  CASCADE` fires (the CLI opens each connection with foreign keys off by default).

### Known TODO (carried forward)

Board/list `dataview` renderers; `wlmdrag.js`; password hashing into
`users.services_json`; Domain-Global-Admin role checks; list↕-across-swimlanes and the
Edit/Clone/Delete/Export move actions.
