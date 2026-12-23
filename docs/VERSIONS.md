# Versions

The person using the app sees these under Settings, What's new.

| Stage | What it means |
| --- | --- |
| Testing | Being tried out. It may not have passed every test. |
| Alpha | Passed its tests on a phone, and features are still landing. |
| Beta | The features for 1.0 are in, and other labs are trying it. |
| Main | In the App Store. The first one is 1.0. |

- **Version**, such as 0.1.7. The last number goes up with each version that ships, however big the
  change, and it can go past 9: 0.1.10 comes after 0.1.9. The middle number goes up only for a
  milestone, such as the first beta, and the owner decides that. So does 1.0.
- **Build**, the number of commits: `git rev-list --count HEAD`. Every change has its own. It is given to
  `xcodebuild` as `CURRENT_PROJECT_VERSION`, so nobody edits it. Without that it is 1.

To ship a version:

1. Add it at the top of `Release.all`, with its `News`.
2. Set `MARKETING_VERSION` to the same number. `ReleaseTests` fails if they differ.
3. Commit, build with the build number, and run every test on a phone.
4. If they pass, tag that commit, such as `v0.1.7-alpha`, and push it. Main versions have no suffix.

Everything up to 0.1.6 was renumbered on 23 December 2026. Those builds called themselves 0.1, 0.5.1
or 0.6 on the phone.
