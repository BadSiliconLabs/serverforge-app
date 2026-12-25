import 'package:material_ui/material_ui.dart';

const appVersion = '0.1.0';

void showAbout(BuildContext context) => showAboutDialog(
      context: context,
      applicationName: 'serverforge',
      applicationVersion: appVersion,
      applicationLegalese: 'Based on the serverforge app by BadSiliconLabs (https://github.com/BadSiliconLabs/serverforge-app)\n\n'
          'Copyright (C) 2026 BadSiliconLabs. Free software under the GNU AGPL v3 or later, with an attribution term (NOTICE). '
          'Source: https://github.com/BadSiliconLabs/serverforge-app',
    );
