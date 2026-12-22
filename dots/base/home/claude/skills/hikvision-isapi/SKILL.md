---
name: hikvision-isapi
description: Facts about Hikvision ISAPI behaviour on real devices. Use when calling ISAPI endpoints or judging their answers on a Hikvision camera or NVR.
---

# Hikvision ISAPI

Proven on a DS-7608NXI-K2 NVR and a DS-2CD1T23G2 camera, by calling them.

## Judging answers

- A successful search POST (`/ISAPI/ContentMgmt/logSearch`) answers 200 with results and no `statusCode`.
- An endpoint the device cannot serve may answer HTTP 500 with `subStatusCode` `deviceError` (camera, `POST /ISAPI/System/workingstatus/chanStatus?format=json`).
- A 200 GET can carry a `ResponseStatus` error body instead of the config.

## Writes

- Sending a config's own GET bytes back with PUT is not always accepted: NVR `PUT /ISAPI/Image/channels/1/BLC` answered `invalidContent`, setting unchanged.
