import 'package:flutter/material.dart';

import '../../../services/maintenance_status_service.dart';
import '../../../widgets/info_button.dart';

/// The daily limit on codes, behind the icon beside each button that sends one.
class CodeInfoButton extends StatelessWidget {
  const CodeInfoButton({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
    valueListenable: MaintenanceStatusService.instance.codesPerDay,
    builder: (_, count, _) => InfoButton(
      title: 'Verification codes',
      message:
          'Each phone number can get ${count ?? 'a few'} codes a day. '
          'The count starts again at midnight.',
    ),
  );
}
