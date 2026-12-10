---
target: abaplint
title: 'rename: APC/AMC applications and MIME objects (SAPC, SAMC, SMIM)'
summary: 'abaplint/abaplint#4965 and #5041 (merged 2026-12-06 and 2026-12-10) rename the APC and AMC applications (SAPC, SAMC) and MIME objects (SMIM, by their file name, with the URL in ABAP literals) - what blocked the namespace rename of the AMC/APC and MIME packages of samples-stack'
priority: high
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5041
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-10
evidence:
  - 'abaplint 2.120.120 Renamer.factory: no SAPC, SAMC, SMIM'
  - 'samples-stack origin/main 7538290: src/07/01 z2ui5_apc_smp_2.sapc.xml, z2ui5_amc_smp_2.samc.xml and the SICF node of the APC application (file name 40 characters with its hash); src/08/01 two SMIM objects (MIME repository)'
  - 'gh search 2026-11-26: abaplint/abaplint#4722 "rename WAPA: the MIME folder of the application moves with it" merged - for the folder of a BSP only'
  - 'samples-stack DEV 2026-11-26: config.renameSkip leaves out src/07 (SAPC, SAMC, SUSH and the ICF node naming the handler class and the channel) and src/08 (its class plays the two SMIM objects of src/08/01 by path) - printed on every npm run rename'
  - 'SAPC and SAMC filed as abaplint/abaplint#4965 (2026-12-06): APPLICATION_ID, the last part of the SAPC PATH, and a renamed class follows as SAPC CLASS_NAME and SAMC PROGRAM_ID (class pool). Tried on samples-stack src/07/01: SAPC, SAMC and the handler class renamed, the same issues before and after. Left open: SMIM - its object name is a GUID, the name to change is the file name in URL, which a name pattern does not reach'
  - 'abaplint/abaplint#4965 merged 2026-12-06: SAPC and SAMC are renamed, a renamed class follows as SAPC CLASS_NAME and SAMC PROGRAM_ID. Left open: SMIM'
  - 'abaplint/abaplint#5041 (2026-12-10, open): SMIM renamed by its file name - the patterns of --rename match the file name, the last part of the URL; URL, FILE_NAME and the data file are renamed, the whole old URL in string literals and templates gets the new file name; a folder is not renamed. 3 core and 1 cli case fail before, core 19616 and cli 42 passing. Not tried on samples-stack src/08/01'
  - 'abaplint/abaplint#5041 merged 2026-12-10: SAPC, SAMC and SMIM are renamed'
---

# rename: APC/AMC applications and MIME objects

## Why

samples-stack has to be renameable like every repository of the ecosystem.
Its AMC/APC package holds an APC application with its SICF node and an AMC
channel, its MIME package two MIME objects. The classes around them rename;
the objects do not, and the APC handler class and the channel id are named
inside them.

## Proposed

- `SAPC`: the application name, its handler class (follows the CLAS rename),
  its SICF node (`/sap/bc/apc/...`, follows the SICF renamer);
- `SAMC`: the application id and channel; the ABAP references are
  `cl_amc_channel_manager=>create_message_producer( i_application_id = '...'
  i_channel_id = '...' )` - literals, see #4719;
- `SMIM`: the MIME path (`/SAP/PUBLIC/<name>/...`) when it contains a renamed
  name; the object itself is keyed by a GUID and keeps it.
