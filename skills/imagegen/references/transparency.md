# Transparency

## Brief

Adapt this to the subject and keep it in every refinement:

```text
Isolate the complete subject on a transparent background with an alpha channel
and generous transparent padding. Keep solid regions opaque, open spaces
transparent, and fine edges clean, without halos or stray pixels.
```

Name any translucent materials or shadows to keep. When extracting a subject from an input, list its identity, geometry, colors, and label text as invariants.

## Acceptance

Both checks are requirements in the inspect step:

1. **Alpha:** read the channel values with image tooling. Empty background and corners are fully transparent, and solid parts of the subject are opaque. An alpha channel can exist and still be fully opaque, and a painted checkerboard fails.
2. **Edges:** composite copies over a light and a dark background, then check the silhouette, open spaces, and fine edges for halos and speckles.

Without tooling to read channel values, report transparency as unverified.
