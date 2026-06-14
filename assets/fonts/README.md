# Bundled fonts

## Google Sans

`Google Sans` is a **proprietary Google font** — it is *not* available on the
public Google Fonts API, so it cannot be fetched at runtime by the
`google_fonts` package like Roboto / Roboto Condensed.

To make the "Google Sans" option in **Configuration → Interface Font** render
the real typeface, drop the licensed font files here, replacing the
placeholders:

- `GoogleSans-Regular.ttf`  (weight 400)
- `GoogleSans-Medium.ttf`   (weight 500)

> The files currently committed are **placeholders** (copies of Roboto) so the
> project builds out of the box. Until you replace them, selecting "Google Sans"
> will look like Roboto. The font family name and weights are already declared
> in `pubspec.yaml`, so no code changes are needed — just swap the files.

You only need a license/right to use Google Sans to ship it.
