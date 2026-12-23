import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Video offers currently in the widget tree, with the page or dialog they are
/// on. AdBanner reads this so a page never has two ad placements at once.
final ValueNotifier<Map<Object, ModalRoute<Object?>?>> adOffersOnScreen =
    ValueNotifier(const {});

/// The one button used for every rewarded-video offer. It has its own colour
/// and an "AD" tag, so it can't be mistaken for a game button.
class AdOfferButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  const AdOfferButton({super.key, required this.label, this.onPressed});

  @override
  State<AdOfferButton> createState() => _AdOfferButtonState();
}

class _AdOfferButtonState extends State<AdOfferButton> {
  final Object _id = Object();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || adOffersOnScreen.value[_id] == route) return;
      adOffersOnScreen.value = {...adOffersOnScreen.value, _id: route};
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      adOffersOnScreen.value = {...adOffersOnScreen.value}..remove(_id);
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: widget.onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xFF37474F),
        foregroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFFFD600), width: 2),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            color: const Color(0xFFFFD600),
            child: Text(
              'AD',
              style: TextStyle(
                color: Colors.black,
                fontSize: 12.sp,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Flexible(
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
