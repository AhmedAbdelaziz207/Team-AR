import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Opens a live barcode scanner sheet (0 AI calls, 100% exact manufacturer macros)
/// with torch toggle and manual barcode entry fallback.
Future<String?> showBarcodeScannerSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: FoodScannerTokens.navyDark,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
    ),
    builder: (_) => const _BarcodeScannerContent(),
  );
}

class _BarcodeScannerContent extends StatefulWidget {
  const _BarcodeScannerContent();

  @override
  State<_BarcodeScannerContent> createState() => _BarcodeScannerContentState();
}

class _BarcodeScannerContentState extends State<_BarcodeScannerContent> {
  late final MobileScannerController _controller;
  late final TextEditingController _manualCtrl;
  bool _hasPopped = false;
  bool _torchOn = false;
  bool _showManual = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
        BarcodeFormat.code128,
      ],
    );
    _manualCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  void _complete(String code) {
    final clean = code.trim();
    if (_hasPopped || clean.length < 6) return;
    _hasPopped = true;
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(clean);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.white30,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        safeTr(
                          'foodScanner.barcodeTitle',
                          fallback: 'مسح باركود المنتج أو زجاجة المياه',
                          context: context,
                        ),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        safeTr(
                          'foodScanner.barcodeSub',
                          fallback: 'دقة 100% من بطاقة المصنّع • مجاني',
                          context: context,
                        ),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.sp,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Flash',
                  onPressed: () {
                    setState(() => _torchOn = !_torchOn);
                    _controller.toggleTorch();
                  },
                  icon: Icon(
                    _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    color: _torchOn ? Colors.amber : Colors.white70,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(16.r),
              child: SizedBox(
                height: 240.h,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _controller,
                      onDetect: (capture) {
                        for (final barcode in capture.barcodes) {
                          final raw = barcode.rawValue;
                          if (raw != null && raw.trim().length >= 6) {
                            _complete(raw);
                            break;
                          }
                        }
                      },
                    ),
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 240.w,
                          height: 120.h,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(color: Colors.amber, width: 2.5),
                          ),
                          child: Align(
                            alignment: Alignment.center,
                            child: Container(
                              height: 2,
                              margin: EdgeInsets.symmetric(horizontal: 12.w),
                              color: Colors.redAccent.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 12.h),
            TextButton.icon(
              onPressed: () => setState(() => _showManual = !_showManual),
              icon: const Icon(Icons.keyboard_rounded, color: Colors.amber),
              label: Text(
                safeTr(
                  'foodScanner.manualBarcodeToggle',
                  fallback: 'إدخال رقم الباركود يدوياً',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
            ),
            if (_showManual) ...[
              SizedBox(height: 6.h),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: '6221000000000',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  SizedBox(
                    height: 48.h,
                    child: ElevatedButton(
                      onPressed: () => _complete(_manualCtrl.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: FoodScannerTokens.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        safeTr('common.search', fallback: 'بحث', context: context),
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
