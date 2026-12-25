import 'dart:developer';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/app_local_keys.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart'
    as admin_user;
import 'package:team_ar/features/payment/logic/payment_cubit.dart';
import 'package:team_ar/features/payment/model/payment_model.dart';
import 'package:team_ar/features/payment/model/pending_registration_data.dart';
import 'package:team_ar/features/payment/repository/payment_repository.dart';
import 'package:team_ar/features/payment/screens/payment_result_screen.dart';
import 'package:team_ar/features/payment/widgets/customer_info_card.dart';
import 'package:team_ar/features/payment/widgets/info_row.dart';
import 'package:team_ar/features/payment/widgets/payment_methods_list.dart';
import 'package:team_ar/features/payment/widgets/plan_details_card.dart';
import 'package:team_ar/features/plans_screen/model/user_plan.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PaymentScreen extends StatefulWidget {
  final String? userId;
  final PendingRegistrationData? pendingRegistration;

  const PaymentScreen({
    super.key,
    this.userId,
    this.pendingRegistration,
  }) : assert(userId != null || pendingRegistration != null);

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late final PaymentCubit _paymentCubit;
  bool _isLoadingUserData = true;
  bool _hasHandledPaymentResult = false;
  admin_user.TraineeModel? _userData;
  UserPlan? _planData;

  @override
  void initState() {
    super.initState();
    _paymentCubit = PaymentCubit(getIt<PaymentRepository>());
    if (widget.pendingRegistration != null) {
      _planData = widget.pendingRegistration!.plan;
      _isLoadingUserData = false;
    } else {
      _fetchUserAndPlan(widget.userId!).whenComplete(() {
        if (mounted) {
          setState(() => _isLoadingUserData = false);
        }
      });
    }
  }

  Future<void> _fetchUserAndPlan(String userId) async {
    try {
      final api = getIt<ApiService>();
      final user = await api.getLoggedUserData(userId);
      if (!mounted) return;
      setState(() => _userData = user);

      final pkgId = user.packageId;
      if (pkgId != null) {
        try {
          final plan = await api.getPlan(pkgId);
          if (mounted) setState(() => _planData = plan);
        } catch (e) {
          debugPrint('فشل في جلب تفاصيل الباقة: $e');
        }
      }
    } catch (e) {
      debugPrint('فشل في جلب بيانات المستخدم: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AppConstants.isReleasedValue) {
      return _buildReleasedModeGuard(context);
    }

    return BlocProvider(
      create: (context) => _paymentCubit,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLocalKeys.payment.tr()),
          centerTitle: true,
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 1,
        ),
        body: SafeArea(
          child: _isLoadingUserData
              ? const Center(child: CircularProgressIndicator())
              : BlocConsumer<PaymentCubit, PaymentState>(
                  listener: _handlePaymentStateChanges,
                  builder: _buildPaymentContent,
                ),
        ),
      ),
    );
  }

  Widget _buildReleasedModeGuard(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalKeys.payment.tr()),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 72.w,
                color: AppColors.newPrimaryColor,
              ),
              SizedBox(height: 24.h),
              Text(
                safeTr(
                  'pay.adminOnlySub',
                  fallback: 'الاشتراك متاح عبر الإدارة فقط',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12.h),
              Text(
                AppLocalKeys.contactAdminToActivate.tr(),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 28.h),
              SizedBox(
                width: double.infinity,
                height: 50.h,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      Routes.login,
                      (route) => false,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.newPrimaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    AppLocalKeys.login.tr(),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: Colors.white,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handlePaymentStateChanges(BuildContext context, PaymentState state) {
    if (state is PaymentError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    } else if (state is PaymentSuccessWithData) {
      _navigateToPaymentResult(
        isSuccess: true,
        message: AppLocalKeys.paymentSuccessCreatingAccount.tr(),
        paymentData: state.paymentData,
        plan: state.plan,
      );
    } else if (state is PaymentFailed) {
      _navigateToPaymentResult(
        isSuccess: false,
        message: state.message,
        paymentData: state.paymentData,
        plan: state.plan,
      );
    } else if (state is PaymentExpired) {
      _navigateToPaymentResult(
        isSuccess: false,
        message: state.message,
        paymentData: state.paymentData,
        plan: state.plan,
      );
    } else if (state is PaymentCancelled) {
      _navigateToPaymentResult(
        isSuccess: false,
        message: state.message,
        paymentData: state.paymentData,
        plan: state.plan,
      );
    } else if (state is PaymentTimedOut) {
      _navigateToPaymentResult(
        isSuccess: false,
        message: state.message,
        paymentData: null,
        plan: _planData,
      );
    } else if (state is PaymentMethodsError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.message),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _navigateToPaymentResult({
    required bool isSuccess,
    required String message,
    PaymentData? paymentData,
    UserPlan? plan,
  }) {
    if (_hasHandledPaymentResult) return;
    final UserPlan? effectivePlan = plan ?? _planData;
    if (effectivePlan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            safeTr(
              'pay.selectPlanFirst',
              fallback: 'لا توجد باقة لعرض نتيجة الدفع',
              context: context,
            ),
          ),
        ),
      );
      return;
    }
    _hasHandledPaymentResult = true;
    final String effectiveEmail =
        widget.pendingRegistration?.email ?? _userData?.email ?? '';

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentResultScreen(
          isSuccess: isSuccess,
          message: message,
          paymentData: paymentData,
          plan: effectivePlan,
          userEmail: effectiveEmail,
          pendingRegistration: widget.pendingRegistration,
          existingUserId: widget.userId,
        ),
      ),
    );
  }

  void _createPaymentWithMethod(int paymentMethodId) {
    final effectivePlan = _planData;
    if (effectivePlan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            safeTr(
              'pay.selectPlanFirst',
              fallback: 'يرجى اختيار الباقة أولاً',
              context: context,
            ),
          ),
        ),
      );
      return;
    }

    if (widget.pendingRegistration != null) {
      final pending = widget.pendingRegistration!;
      final tempReference = 'pending_${DateTime.now().millisecondsSinceEpoch}';
      _paymentCubit.createPayment(
        customerName: pending.displayName,
        customerEmail: pending.email,
        plan: effectivePlan,
        userId: tempReference,
        paymentMethodId: paymentMethodId,
      );
      return;
    }

    final userId = widget.userId!;
    Future<void> proceedWith(String name, String email) async {
      await _paymentCubit.createPayment(
        customerName: name,
        customerEmail: email,
        plan: effectivePlan,
        userId: userId,
        paymentMethodId: paymentMethodId,
      );
    }

    final name = _userData?.name ?? _userData?.userName ?? '';
    final email = _userData?.email ?? '';

    if (name.isEmpty || email.isEmpty) {
      getIt<ApiService>().getLoggedUserData(userId).then((user) {
        if (!mounted) return;
        setState(() => _userData = user);
        final fallbackName = user.name ?? user.userName ?? '';
        final fallbackEmail = user.email ?? '';
        if (fallbackName.isEmpty || fallbackEmail.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                safeTr(
                  'pay.customerLoadError',
                  fallback: 'تعذر الحصول على بيانات العميل. يرجى المحاولة مرة أخرى.',
                  context: context,
                ),
              ),
            ),
          );
          return;
        }
        proceedWith(fallbackName, fallbackEmail);
      }).catchError((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              safeTr(
                'pay.customerLoadError',
                fallback: 'تعذر الحصول على بيانات العميل. يرجى المحاولة مرة أخرى.',
                context: context,
              ),
            ),
          ),
        );
      });
    } else {
      proceedWith(name, email);
    }
  }

  Widget _buildPaymentContent(BuildContext context, PaymentState state) {
    if (state is PaymentLoading || state is PaymentVerifying) {
      return _buildLoadingWidget(
        isVerifying: state is PaymentVerifying,
      );
    }
    if (state is PaymentCreated) {
      return _buildPaymentWebView(state.paymentData, state);
    }
    if (state is PaymentMethodsLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is PaymentMethodsLoaded) {
      return PaymentMethodsList(
        methods: state.paymentMethods,
        onSelect: (m) => _createPaymentWithMethod(m.id),
      );
    }
    return _buildInitialScreen();
  }

  Widget _buildLoadingWidget({bool isVerifying = false}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          SizedBox(height: 16.h),
          Text(
            isVerifying
                ? safeTr('pay.verifyingInvoice',
                    fallback: 'جاري التحقق من سداد الفاتورة...', context: context)
                : safeTr('pay.processingPayment',
                    fallback: 'جاري معالجة الدفع...', context: context),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInitialScreen() {
    final UserPlan? effectivePlan = _planData;
    final String name = widget.pendingRegistration?.displayName ??
        _userData?.name ??
        _userData?.userName ??
        '';
    final String email =
        widget.pendingRegistration?.email ?? _userData?.email ?? '';

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 32.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            safeTr('pay.reviewOrder', fallback: 'مراجعة الطلب', context: context),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 22.sp,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            safeTr(
              'pay.completePaymentNote',
              fallback: 'يرجى إتمام الدفع لتفعيل حسابك واشتراكك فوراً',
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14.sp,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: 28.h),
          if (effectivePlan != null) PlanDetailsCard(plan: effectivePlan),
          SizedBox(height: 20.h),
          CustomerInfoCard(
            customerName: name,
            customerEmail: email,
          ),
          SizedBox(height: 40.h),
          _buildPaymentButton(),
        ],
      ),
    );
  }

  Widget _buildPaymentButton() {
    return Container(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: AppColors.newPrimaryColor.withValues(alpha: 0.3),
            blurRadius: 20,
            spreadRadius: 2,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 56.h,
        child: ElevatedButton(
          onPressed: () => _paymentCubit.getPaymentMethods(),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.newPrimaryColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                safeTr(
                  'pay.chooseMethod',
                  fallback: 'اختيار طريقة الدفع',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white,
                  fontSize: 17.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: 12.w),
              Icon(Icons.payment, color: Colors.white, size: 24.sp),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentWebView(PaymentData paymentData, PaymentState state) {
    log('Redirect to url: ${paymentData.redirectTo}');
    if (paymentData.redirectTo == null || paymentData.redirectTo!.isEmpty) {
      return _buildPaymentInstructions(paymentData, state);
    }

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (_hasHandledPaymentResult || !mounted) return;
            final lowerUrl = url.toLowerCase();

            if (lowerUrl.contains('success')) {
              Future.delayed(const Duration(seconds: 1), () {
                if (!mounted) return;
                _navigateToPaymentResult(
                  isSuccess: true,
                  message: safeTr(
                    'pay.paymentSuccessShort',
                    fallback: 'تم الدفع بنجاح!',
                    context: context,
                  ),
                  paymentData: paymentData,
                  plan: _planData,
                );
              });
            } else if (lowerUrl.contains('fail') ||
                lowerUrl.contains('error')) {
              _navigateToPaymentResult(
                isSuccess: false,
                message: safeTr(
                  'pay.paymentFailedShort',
                  fallback: 'فشلت عملية الدفع',
                  context: context,
                ),
                paymentData: paymentData,
                plan: _planData,
              );
            } else if (lowerUrl.contains('cancel')) {
              _navigateToPaymentResult(
                isSuccess: false,
                message: safeTr(
                  'pay.paymentCancelled',
                  fallback: 'تم إلغاء عملية الدفع',
                  context: context,
                ),
                paymentData: paymentData,
                plan: _planData,
              );
            }
          },
          onWebResourceError: (WebResourceError error) {
            if (!mounted || error.isForMainFrame != true) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  safeTr(
                    'pay.webviewError',
                    fallback: 'حدث خطأ في تحميل صفحة الدفع',
                    context: context,
                  ),
                ),
                backgroundColor: Colors.orange,
              ),
            );
          },
        ),
      );

    controller.loadRequest(Uri.parse(paymentData.redirectTo!));
    return WebViewWidget(controller: controller);
  }

  Widget _buildPaymentInstructions(
    PaymentData paymentData,
    PaymentState state,
  ) {
    final bool isVerifying = state is PaymentVerifying;
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long_rounded,
            size: 64.w,
            color: AppColors.newPrimaryColor,
          ),
          SizedBox(height: 20.h),
          Text(
            safeTr(
              'pay.paymentInstructions',
              fallback: 'تعليمات الدفع',
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 16.h),
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              children: [
                InfoRow(
                  label: safeTr('pay.invoiceNumberLabel',
                      fallback: 'رقم الفاتورة:', context: context),
                  value: paymentData.invoiceId.toString(),
                ),
                InfoRow(
                  label: safeTr('pay.amountLabel',
                      fallback: 'المبلغ:', context: context),
                  value: '${paymentData.amount} ${paymentData.currency}',
                ),
                if (paymentData.expireDate != null)
                  InfoRow(
                    label: safeTr('pay.expiresAtLabel',
                        fallback: 'تنتهي في:', context: context),
                    value: paymentData.expireDate!,
                  ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          if (paymentData.fawryCode != null)
            _buildFawryInstructions(paymentData),
          SizedBox(height: 28.h),
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: Colors.blue[200]!),
            ),
            child: Text(
              safeTr(
                'pay.afterFawryHint',
                fallback:
                    'بعد سداد الفاتورة، اضغط على زر التحقق لتأكيد الدفع وتفعيل حسابك تلقائياً:',
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13.sp,
                color: Colors.blue[800],
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          SizedBox(height: 16.h),
          SizedBox(
            width: double.infinity,
            height: 52.h,
            child: ElevatedButton.icon(
              onPressed: isVerifying
                  ? null
                  : () => _paymentCubit.verifyManualPaymentStatus(
                        paymentData.invoiceId.toString(),
                      ),
              icon: isVerifying
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.verified_rounded),
              label: Text(
                isVerifying
                    ? safeTr('pay.verifyingShort',
                        fallback: 'جاري التحقق...', context: context)
                    : safeTr('pay.verifyPaymentBtn',
                        fallback: 'التحقق من حالة الدفع', context: context),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.newPrimaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              safeTr(
                'pay.cancelAndBack',
                fallback: 'إلغاء العملية والعودة',
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14.sp,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFawryInstructions(PaymentData paymentData) {
    return Column(
      children: [
        Text(
          safeTr(
            'pay.fawryPointHint',
            fallback: 'توجه إلى أقرب نقطة فوري واستخدم الكود التالي:',
            context: context,
          ),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15.sp,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade800,
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 14.h),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: 22.h, horizontal: 16.w),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            border: Border.all(color: Colors.amber.shade400, width: 2),
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Column(
            children: [
              Text(
                safeTr(
                  'pay.fawryCodeTitle',
                  fallback: 'كود الدفع (Fawry)',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  color: Colors.amber.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                paymentData.fawryCode!,
                style: TextStyle(
                  fontSize: 32.sp,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
