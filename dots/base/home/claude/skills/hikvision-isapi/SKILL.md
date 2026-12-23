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

## Log search

Proven with `POST /ISAPI/ContentMgmt/logSearch` on both devices.

- `metaId` filters by type: `log.hikvision.com/Operation`, `log.hikvision.com/Exception`, or one full type such as `log.hikvision.com/Operation/devicePowerOn`. Case does not matter.
- An unknown type answers 200 with 0 entries, so an empty result does not prove the type name is right.
- Real type names can differ from the guide: failed login is `Exception/illlegealAccess` (camera), recording error is `Exception/recordError` (NVR).
- The NVR writes `StartDateTime` in local time but ends it with `Z`. The camera writes real UTC.

## Field values

- `deviceUpTime` (`/ISAPI/System/status`) is seconds since start; it matches the last `devicePowerOn` log entry.
- `bitRate` in `workingstatus` is in bps, although the guide says kbps.
- `GET /ISAPI/System/Network/POE` on an NVR can answer with a `PPPoEList`, not PoE ports.
- `GET /ISAPI/System/Network/interfaces/1/link` on the NVR gave `speed` 0 while the network worked.

## Writes

- Sending a config's own GET bytes back with PUT is not always accepted: NVR `PUT /ISAPI/Image/channels/1/BLC` answered `invalidContent`, setting unchanged.
