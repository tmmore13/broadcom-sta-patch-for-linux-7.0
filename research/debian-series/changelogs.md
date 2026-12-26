# Changelogs: broadcom-sta 6.30.223.271 -30 .. -33 (verbatim)

Source of these verbatim stanzas: `debian/changelog` inside the downloaded `.debian.tar.xz`
files (`src/rev-33/`, verified against their `.dsc` SHA256 sums):

```text
broadcom-sta (6.30.223.271-33) unstable; urgency=low

  * debian/patches: 48-linux74.patch (to support Linux 7.4.0-rc4, based on
    https://github.com/joanbm/broadcom-wl-linux-mainline/blob/master/patches/024-linux704.patch,
    closes: #1155588)

 -- Eduard Bloch <blade@debian.org>  Sun, 29 Nov 2026 21:51:33 +0100


```

## 6.30.223.271-32 (unstable)

```text
broadcom-sta (6.30.223.271-32) unstable; urgency=medium

  * Upload to unstable.

 -- Eduard Bloch <blade@debian.org>  Wed, 19 Aug 2026 00:29:34 +0200


```

## 6.30.223.271-31 (experimental)

```text
broadcom-sta (6.30.223.271-31) experimental; urgency=low

  * debian/patches: 47-linux72.patch (based on
    https://github.com/joanbm/broadcom-wl-linux-mainline/blob/master/patches/023-linux702.patch)

 -- Eduard Bloch <blade@debian.org>  Wed, 22 Jul 2026 23:19:01 +0200


```

## 6.30.223.271-30 (unstable) and the 30~exp1 entry that actually introduced the new patches

```text
broadcom-sta (6.30.223.271-30) unstable; urgency=medium

  * Upload to unstable.

 -- Roger Shimizu <rosh@debian.org>  Wed, 24 Jun 2026 00:04:32 -0700

broadcom-sta (6.30.223.271-30~exp1) experimental; urgency=medium

  [ Alessio Faina ]
  * Re-introduced missed patch for LP: #2030978 (LP: #2143839)
    - debian/patches: 45-broadcom-wl-fix-linux-6.5.patch

  [ Roger Shimizu ]
  * Add patch from Joshua Gatley-Dewing to fix build for linux-7.1
    (Closes: #1136423).

 -- Roger Shimizu <rosh@debian.org>  Mon, 22 Jun 2026 02:29:59 -0700


```

## For context: Debian 6.30.223.271-29 (the base of the installed Ubuntu package)

```text
broadcom-sta (6.30.223.271-29) unstable; urgency=medium

  [ Diego Escalante Urrelo ]
  * debian: Fix lintian --pedantic warnings.
  * debian: Upgrade to latest packaging standards.
  * debian/patches: Minor pq reformat noise.
  * debian/patches: Fix build for linux-6.17 (Closes: #1106546, #1119951).

 -- Roger Shimizu <rosh@debian.org>  Sat, 08 Nov 2025 22:49:03 -0800


```

## Installed Ubuntu baseline: 6.30.223.271-29ubuntu1 (from local pristine copy)

```text
broadcom-sta (6.30.223.271-29ubuntu1) resolute; urgency=medium

  * Re-introduced missed patch for LP: #2030978 (LP: #2143839)
    - debian/patches: 45-broadcom-wl-fix-linux-6.5.patch

 -- Alessio Faina <alessio.faina@canonical.com>  Tue, 10 Mar 2026 15:03:27 +0100


```
