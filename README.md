# PeerLearn

Flutter app for peer teaching and learning sessions.

## Agent Tab (Groq)

The app includes an `Agent` tab between `Sessions` and `Profile`.

- Uses model: `llama-3.1-8b-instant` (configurable)
- Adapts responses to existing teaching/learning skills
- If user adds a new skill in the prompt, guidance adapts to that skill
- Suggests learning concepts per skill

## Configure API Key

Do not hardcode the key in source files. Pass it using `--dart-define`.

```bash
flutter run \
	--dart-define=GROQ_API_KEY=YOUR_GROQ_API_KEY \
	--dart-define=GROQ_MODEL=llama-3.1-8b-instant
```

If `GROQ_MODEL` is omitted, it defaults to
`llama-3.1-8b-instant`.
