import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/widgets.dart';
import '../data/location/location_service.dart';
import 'ui_helpers.dart';

/// Reads the device's position and hands it over to fill in an address.
class CurrentLocationButton extends ConsumerStatefulWidget {
  const CurrentLocationButton({super.key, required this.onFound});

  final ValueChanged<CurrentPlace> onFound;

  @override
  ConsumerState<CurrentLocationButton> createState() =>
      _CurrentLocationButtonState();
}

class _CurrentLocationButtonState extends ConsumerState<CurrentLocationButton> {
  bool _busy = false;

  Future<void> _find() async {
    setState(() => _busy = true);
    final res = await ref.read(locationServiceProvider).currentPlace();
    if (!mounted) return;
    setState(() => _busy = false);
    final place = res.value;
    if (place == null) {
      showFixMateSnack(context, res.failure!.message, isError: true);
      return;
    }
    widget.onFound(place);
    showFixMateSnack(
      context,
      place.address.isEmpty
          ? 'Location found, but not its address. Please type the address.'
          : 'Location found. Add your house or shop number.',
    );
  }

  @override
  Widget build(BuildContext context) => FixMateButton(
    label: _busy ? 'Finding your location...' : 'Use Current Location',
    icon: Icons.my_location_rounded,
    variant: FixMateButtonVariant.secondary,
    size: FixMateButtonSize.sm,
    isLoading: _busy,
    onPressed: _find,
  );
}
