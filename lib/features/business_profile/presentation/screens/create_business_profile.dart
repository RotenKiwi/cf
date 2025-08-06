import 'dart:developer';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cyverse_app/common/enums/dialogu_type.dart';
import 'package:cyverse_app/common/extensions/build_context_extensions.dart';
import 'package:cyverse_app/common/extensions/string_extention_helper.dart';
import 'package:cyverse_app/common/widgets/app_dropdown/app_dropdown.dart';
import 'package:cyverse_app/common/widgets/buttons/app_common_button.dart';
import 'package:cyverse_app/common/widgets/buttons/no_padding_icon_button.dart';
import 'package:cyverse_app/data/services/dependency_injection/dependency_injection.dart';
import 'package:cyverse_app/features/basic_profile/model/address_model.dart';
import 'package:cyverse_app/features/basic_profile/repos/basic_profile.dart';
import 'package:cyverse_app/features/business_profile/model/get_business_detail_res.dart';
import 'package:cyverse_app/features/business_profile/presentation/screens/add_service_area.dart';
import 'package:cyverse_app/features/business_profile/providers/get_business_details_provider.dart';
import 'package:cyverse_app/features/business_profile/providers/update_business_details_provider.dart';
import 'package:cyverse_app/utils/helper/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../routings/route_names.dart';
import '../../../../common/widgets/form_field/from_field.dart';
import '../../../../data/services/general/general_data.dart';
import '../../../../networking/api_error_exception.dart';
import '../../../../styles/global_style.dart';
import '../../../../utils/constants/route_argument_keys.dart';
import '../../../../utils/helper/spacing.dart';
import '../../../../utils/validator/validators.dart';
import '../../../auth/models/country_code_model.dart';
import '../../../dashboard/presentations/widgets/search_field.dart';
import '../../model/busniess_details_provider_model_class.dart';

class CreateBusinessProfile extends ConsumerStatefulWidget {
  static const String routeName = 'create-business-profile';

  CreateBusinessProfile({
    super.key,
    this.isUpdating = false,
  });

  bool? isUpdating;

  @override
  ConsumerState<CreateBusinessProfile> createState() =>
      _CreateBusinessProfileState();
}

class _CreateBusinessProfileState extends ConsumerState<CreateBusinessProfile>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _businessNameController = TextEditingController();
  final TextEditingController _businessEmailController =
      TextEditingController();
  final TextEditingController _businessContactController =
      TextEditingController();
  final TextEditingController _businessAddressController =
      TextEditingController();
  final TextEditingController _businessDescriptionController =
      TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController searchController = TextEditingController();
  
  String mobileNumber = "";
  List<CountryCodeModel> countryCodes = [];
  CountryCodeModel? selectedCountryCode;
  String? _selectedBusinessLogoPath;
  bool _isInitialDataLoaded = false;

  int _selectedStep = 0;
  bool isFetchingCountryCode = false;
  final _fromDetailsKey = GlobalKey<FormState>();
  bool updateBusinessProfileImage = false;

  List<Address>? _userAddressList = [];
  BusinessTypes? _selectedBusinessType;

  String orderAcceptMode = "manual";
  String orderPayMode = "all";

  // Performance optimization: Keep alive to prevent rebuilds
  @override
  bool get wantKeepAlive => true;

  Future getCountryCode() async {
    if (mounted) {
      countryCodes = ref.watch(countryCodeDataProvider);
    }
  }

  @override
  void initState() {
    super.initState();
    // Defer heavy operations
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeAsync();
    });
  }

  void _initializeAsync() async {
    try {
      await getCountryCode();
    } catch (e) {
      debugPrint('Error initializing country codes: $e');
    }
  }

  @override
  void didUpdateWidget(covariant CreateBusinessProfile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isUpdating != widget.isUpdating) {
      _isInitialDataLoaded = false;
    }
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _businessEmailController.dispose();
    _businessContactController.dispose();
    _businessAddressController.dispose();
    _businessDescriptionController.dispose();
    phoneController.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    
    final businessDetailsAsyncValue =
        ref.watch(getBusinessDetailsFutureProvider);
    
    return GestureDetector(
      onTap: () {
        context.hideKeyboard();
      },
      child: Scaffold(
          appBar: AppBar(
            centerTitle: false,
            title: Text(
              'Business Profile',
              style: context.textTheme.headlineLarge,
            ),
          ),
          body: _selectedStep == 0
              ? businessDetailsAsyncValue.when(
                  skipLoadingOnRefresh: false,
                  skipLoadingOnReload: false,
                  data: (businessDetails) {
                    if (widget.isUpdating == true &&
                        !_isInitialDataLoaded &&
                        businessDetails.businessDetails != null) {
                      _populateFormData(businessDetails);
                    } else if (widget.isUpdating != true &&
                        !_isInitialDataLoaded) {
                      _isInitialDataLoaded = true;
                    }

                    _updateProviders(businessDetails);
                    return basicDetailsForm(context, businessDetails);
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  error: (error, _) => Center(
                    child: Text("Error fetching business details: $error"),
                  ),
                )
              : AddServiceArea(
                  fromCreateBusinessPage: true,
                )),
    );
  }

  void _populateFormData(GetBusinessDetailRes businessDetails) {
    final businessDetail = businessDetails.businessDetails!;
    
    _businessNameController.text = businessDetail.bmName!;
    _businessEmailController.text = businessDetail.bmEmail!;
    _businessContactController.text = businessDetail.businessContact!;
    
    phoneController.text = businessDetail.businessContact!.replaceFirst(
      businessDetail.businessContact!.substring(0, 3),
      '',
    );
    
    mobileNumber = phoneController.text;
    
    if (countryCodes.isNotEmpty) {
      selectedCountryCode = countryCodes.firstWhere(
        (element) =>
            element.callingCode ==
            businessDetail.businessContact!.substring(0, 3),
        orElse: () => countryCodes.first,
      );
    }
    
    _selectedBusinessLogoPath = businessDetail.path;
    _userAddressList = businessDetail.locAddress ?? [];
    
    _businessAddressController.text = _userAddressList?.isNotEmpty ?? false
        ? "${_userAddressList?.first.adrName ?? ''}, ${_userAddressList?.first.addressLine1 ?? ''}, ${_userAddressList?.first.addressLine2 ?? ''}"
        : '';
    
    _businessDescriptionController.text = businessDetail.bmDesc!;
    _isInitialDataLoaded = true;
    
    _selectedBusinessType = businessDetails.businessTypes
        .where((element) => element.id == businessDetail.bmType)
        .first;
    
    orderPayMode = businessDetail.bmPayMode ?? "all";
    orderAcceptMode = businessDetail.bmMode ?? "manual";
  }

  void _updateProviders(GetBusinessDetailRes businessDetails) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      
      try {
        if (businessDetails.businessDetails != null) {
          if (businessDetails.businessDetails?.bmType != null) {
            ref
                .read(selectedBusinessTypesProvider.notifier)
                .setSelectedBusinessType(
                  businessDetails.businessTypes.firstWhere(
                      (element) =>
                          element.id ==
                          businessDetails.businessDetails!.bmType,
                      orElse: () => businessDetails.businessTypes.first),
                );
          } else {
            ref
                .read(selectedBusinessTypesProvider.notifier)
                .setSelectedBusinessType(null);
          }
        } else {
          ref
              .read(selectedBusinessTypesProvider.notifier)
              .setSelectedBusinessType(null);
        }
        
        ref
            .read(businessTypesDropdownProvider.notifier)
            .setBusinessTypes(businessDetails.businessTypes);
      } catch (e) {
        debugPrint('Error updating providers: $e');
      }
    });
  }

  Widget basicDetailsForm(
    BuildContext context,
    GetBusinessDetailRes businessDetails,
  ) {
    return SingleChildScrollView(
      child: Form(
        key: _fromDetailsKey,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Basic Details',
                style: context.textTheme.headlineMedium!
                    .copyWith(color: context.theme.colorScheme.primary),
              ),
              const SizedBox(height: Spacing.s28),
              CustomTextFormField(
                title: 'Business Name *',
                controller: _businessNameController,
                hint: "enter business name",
                validator: Validator.isRequired,
              ),
              const SizedBox(height: Spacing.s12),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 5),
                child: FormFieldLabel(label: 'Business Type'),
              ),
              AppDropdown(
                hintText: "please select business type",
                itemList: ref.watch(businessTypesDropdownProvider),
                selectedItem: ref.watch(selectedBusinessTypesProvider),
                validator: (value) => Validator.isRequiredDropdown(value),
                onChanged: (value) {
                  setState(() {
                    _selectedBusinessType = value;
                  });
                },
              ),
              const SizedBox(height: Spacing.s12),
              _buildOrderAcceptanceSection(),
              const SizedBox(height: Spacing.s12),
              _buildOrderPaymentSection(),
              const SizedBox(height: Spacing.s12),
              CustomTextFormField(
                title: 'Business Email *',
                controller: _businessEmailController,
                hint: "enter business email",
                validator: (value) => Validator.email(value),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: Spacing.s12),
              _buildPhoneSection(),
              const SizedBox(height: Spacing.s12),
              _buildAddressSection(),
              const SizedBox(height: Spacing.s12),
              CustomTextFormField(
                title: 'Business Description',
                controller: _businessDescriptionController,
                hint: "enter business description",
                maxLines: 5,
              ),
              const SizedBox(height: Spacing.s12),
              _buildLogoSection(businessDetails),
              const SizedBox(height: Spacing.s12),
              _buildActionButtons(),
              const SizedBox(height: Spacing.s48),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderAcceptanceSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const FormFieldLabel(label: "Select Order Acceptance Mode"),
            const SizedBox(width: 8.0),
            NoPaddingIconButton(
              child: const Icon(Icons.info_outline),
              onTap: () {
                context.showDialogWithButton(
                  title: "Order Acceptance Mode",
                  body:
                      ("By selecting Manual mode, you will have to manually accept every purchase request that you get. \n By Selecting Auto-Confirm mode the purchase requests will be auto-confirmed and moved to deliverables"),
                  buttonText: "Okay",
                  onPressed: () => context.pop(),
                );
              },
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            SizedBox(
              width: context.width * 0.3,
              child: RadioListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  "Manual",
                  style: context.textTheme.labelLarge,
                ),
                value: "manual",
                groupValue: orderAcceptMode,
                onChanged: (value) {
                  setState(() {
                    orderAcceptMode = value!.toLowerCase();
                  });
                },
              ),
            ),
            SizedBox(
              width: context.width * 0.4,
              child: RadioListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  "Auto-Confirm",
                  style: context.textTheme.labelLarge,
                ),
                value: "auto",
                groupValue: orderAcceptMode,
                onChanged: (value) {
                  setState(() {
                    orderAcceptMode = value!.toLowerCase();
                  });
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOrderPaymentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const FormFieldLabel(label: "Select Order Payment Mode Mode"),
            const SizedBox(width: 8.0),
            NoPaddingIconButton(
              child: const Icon(Icons.info_outline),
              onTap: () {
                context.showDialogWithButton(
                  title: "Order Payment Mode",
                  body:
                      ("By Selecting COD, all orders will be Cash on Delivery. \n By Selecting Pre-Paid, all orders will be pre paid. \n By Selecting Both, buyers can choose what mode of payment they want to opt for."),
                  buttonText: "Okay",
                  onPressed: () => context.pop(),
                );
              },
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            SizedBox(
              width: context.width * 0.3,
              child: RadioListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  "Both",
                  style: context.textTheme.labelLarge,
                ),
                value: "all",
                groupValue: orderPayMode,
                onChanged: (value) {
                  setState(() {
                    orderPayMode = value!.toLowerCase();
                  });
                },
              ),
            ),
            SizedBox(
              width: context.width * 0.3,
              child: RadioListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  "Pre-Paid",
                  style: context.textTheme.labelLarge,
                ),
                value: "prepaid",
                groupValue: orderPayMode,
                onChanged: (value) {
                  setState(() {
                    orderPayMode = value!.toLowerCase();
                  });
                },
              ),
            ),
            SizedBox(
              width: context.width * 0.3,
              child: RadioListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  "COD",
                  style: context.textTheme.labelLarge,
                ),
                value: "cod",
                groupValue: orderPayMode,
                onChanged: (value) {
                  setState(() {
                    orderPayMode = value!.toLowerCase();
                  });
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhoneSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormFieldLabel(
          label: 'Business Contact with country code *',
        ),
        TextFormField(
          controller: phoneController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Mobile Number',
            hintStyle: context.textTheme.labelLarge!.copyWith(
              color: Theme.of(context).hintColor,
            ),
            contentPadding: EdgeInsets.zero,
            enabledBorder: OutlineInputBorder(
              borderRadius: GlobalStyles.formFieldRadius,
              borderSide: BorderSide(
                color: Theme.of(context).hintColor,
              ),
            ),
            border: OutlineInputBorder(
              borderRadius: GlobalStyles.formFieldRadius,
              borderSide: BorderSide(
                color: Theme.of(context).hintColor,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: GlobalStyles.formFieldRadius,
              borderSide: BorderSide(
                color: Theme.of(context).hintColor,
              ),
            ),
            prefixIcon: _buildCountryCodePicker(),
          ),
          onChanged: (value) {
            setState(() {
              mobileNumber = value;
            });
          },
          validator: (value) => Validator.phoneNumber(
              value: value,
              digitsAllowed:
                  selectedCountryCode?.countryCode == "ZA" ? 9 : 10),
        ),
      ],
    );
  }

  Widget _buildCountryCodePicker() {
    return Padding(
      padding: const EdgeInsets.only(right: 12.0),
      child: Padding(
        padding: const EdgeInsets.only(left: 8.0),
        child: isFetchingCountryCode
            ? Padding(
                padding: const EdgeInsets.all(12.0),
                child: SizedBox(
                    height: 20,
                    width: 20,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: Theme.of(context).hintColor,
                        strokeWidth: 2.0,
                      ),
                    )),
              )
            : IconButton(
                icon: Text(
                  selectedCountryCode?.callingCode ?? 'Ph Code',
                  style: context.textTheme.labelLarge!.copyWith(
                    color: selectedCountryCode?.callingCode != null
                        ? null
                        : Theme.of(context).hintColor,
                  ),
                ),
                onPressed: () => _showCountryCodeDialog(),
              ),
      ),
    );
  }

  void _showCountryCodeDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, changeState) {
          return AlertDialog(
            title: SearchField(
              searchController: searchController,
              onChanged: (value) {
                changeState(() {
                  searchController.text = value;
                });
              },
            ),
            content: SizedBox(
              width: context.width * 0.8,
              height: context.height * 0.6,
              child: ListView.builder(
                itemCount: countryCodes.length,
                itemBuilder: (context, index) {
                  var currentCountry = countryCodes[index];
                  return (currentCountry.callingCode
                              .toLowerCase()
                              .contains(searchController.text.toLowerCase()) ||
                          currentCountry.countryName
                              .toLowerCase()
                              .contains(searchController.text.toLowerCase()))
                      ? ListTile(
                          leading: Text(
                            currentCountry.callingCode,
                            style: const TextStyle(fontSize: 16.0),
                          ),
                          title: Text(currentCountry.countryName),
                          onTap: () {
                            setState(() {
                              selectedCountryCode = currentCountry;
                            });
                            context.pop();
                          },
                        )
                      : const SizedBox.shrink();
                },
              ),
            ),
          );
        });
      },
    );
  }

  Widget _buildAddressSection() {
    return CustomTextFormField(
      title: 'Business Address',
      controller: _businessAddressController,
      hint: "enter business address",
      maxLines: 5,
      enable: false,
      isShowEditButton: true,
      validator: (value) => Validator.isRequired(value),
      onEdit: () => _navigateToAddressScreen(),
    );
  }

  Future<void> _navigateToAddressScreen() async {
    try {
      // Show loading indicator for better UX
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        },
      );

      // Small delay to ensure smooth transition
      await Future.delayed(const Duration(milliseconds: 200));
      
      if (!mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      List<Address>? value = await context.push(
        RouteNames.addUserAddress.routePath(),
        extra: {
          RouteArgumentKeys.isFromBusinessAddress: true,
        },
      );
      
      if (value != null && mounted) {
        setState(() {
          _userAddressList = value;
          _businessAddressController.text = _userAddressList?.isNotEmpty ?? false
              ? "${_userAddressList?.first.adrName ?? ''}, ${_userAddressList?.first.addressLine1 ?? ''}, ${_userAddressList?.first.addressLine2 ?? ''}, ${_userAddressList?.first.city ?? ''}, ${_userAddressList?.first.state ?? ''}, ${_userAddressList?.first.country ?? ''}, ${_userAddressList?.first.postalCode ?? ''}"
              : '';
        });
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Ensure loading dialog is closed
      }
      debugPrint('Error navigating to address screen: $e');
    }
  }

  Widget _buildLogoSection(GetBusinessDetailRes businessDetails) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormFieldLabel(label: 'Choose Business Logo'),
        const SizedBox(height: Spacing.s12),
        if (widget.isUpdating == true &&
            updateBusinessProfileImage == false &&
            businessDetails.businessDetails?.path != null)
          _buildExistingLogo(businessDetails)
        else if (_selectedBusinessLogoPath?.isNotEmpty ?? false)
          _buildSelectedLogo()
        else
          _buildLogoPlaceholder(),
      ],
    );
  }

  Widget _buildExistingLogo(GetBusinessDetailRes businessDetails) {
    return Stack(
      children: [
        CachedNetworkImage(
          imageUrl: businessDetails.businessDetails?.path ?? '',
          imageBuilder: (context, imageProvider) {
            return Container(
              height: 150,
              width: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8.0),
                image: DecorationImage(image: imageProvider),
              ),
            );
          },
          placeholder: (context, url) => const Padding(
            padding: EdgeInsets.all(16.0),
            child: CircularProgressIndicator(),
          ),
          errorWidget: (context, url, error) => ClipRRect(
              borderRadius: BorderRadius.circular(10.0),
              child: Image.asset('assets/item_placeholder.png')),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: InkWell(
            onTap: () {
              setState(() {
                _selectedBusinessLogoPath = null;
                updateBusinessProfileImage = true;
              });
            },
            child: Container(
              decoration: BoxDecoration(
                color: context.theme.colorScheme.onPrimary.withAlpha(100),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.delete, color: Colors.red),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedLogo() {
    return InkWell(
      onTap: () => _pickImage(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: context.theme.primaryColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.theme.hintColor,
                ),
              ),
              child: Image.file(
                File(_selectedBusinessLogoPath ?? ''),
                height: 150,
                width: 150,
                fit: BoxFit.contain,
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: InkWell(
                onTap: () => setState(() {
                  _selectedBusinessLogoPath = null;
                }),
                child: Container(
                  decoration: BoxDecoration(
                    color: context.theme.colorScheme.onPrimary.withAlpha(100),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Icon(
                      Icons.delete,
                      color: Colors.red,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoPlaceholder() {
    return InkWell(
      onTap: () => _pickImage(),
      child: Container(
        height: 100,
        width: 100,
        decoration: BoxDecoration(
          color: context.theme.primaryColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: context.theme.hintColor,
          ),
        ),
        child: const Icon(Icons.add_a_photo),
      ),
    );
  }

  Future<void> _pickImage() async {
    try {
      String? imagePath = await ref
          .read(filePickerHelperProvider)
          .pickImage(
            source: ImageSource.gallery,
            context: context,
          );
      
      if (imagePath != null && mounted) {
        setState(() {
          updateBusinessProfileImage = true;
          _selectedBusinessLogoPath = imagePath;
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          width: context.width * 0.42,
          child: AppCommonButton(
            title: 'Cancel',
            backgroundColor: context.theme.highlightColor,
            textColor: context.theme.colorScheme.primary,
            onTap: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
          ),
        ),
        SizedBox(
          width: context.width * 0.42,
          child: AppCommonButton(
            title: widget.isUpdating == true ? 'Update' : 'Create',
            isLoading: ref.watch(businessDetailsProvider).isLoading,
            onTap: () => _handleSubmit(),
          ),
        )
      ],
    );
  }

  Future<void> _handleSubmit() async {
    if (!_fromDetailsKey.currentState!.validate()) return;

    ref
        .read(selectedBusinessTypesProvider.notifier)
        .setSelectedBusinessType(_selectedBusinessType);

    File? logoFile;
    if (updateBusinessProfileImage &&
        (_selectedBusinessLogoPath?.isNotEmpty ?? false)) {
      logoFile = File(_selectedBusinessLogoPath ?? '');
    }
    
    Dependency.logging.log(logoFile?.path ?? 'no path');
    log(orderPayMode);
    log(orderAcceptMode);
    
    try {
      await ref
          .read(businessDetailsProvider.notifier)
          .updateBusinessDetails(
            businessTypeId: _selectedBusinessType!.id.toString(),
            businessName: _businessNameController.text.trim(),
            businessAddress: _userAddressList ?? [],
            businessEmail: _businessEmailController.text.trim(),
            businessContact:
                "${selectedCountryCode!.callingCode} ${mobileNumber.trim()}",
            businessLogo: logoFile,
            businessDescription: _businessDescriptionController.text.trim(),
            orderAcceptMode: orderAcceptMode,
            orderPayMode: orderPayMode,
          );

      await ref.read(basicProfileProvider).getProfileDetails();

      final status = ref.read(businessDetailsProvider).status;

      if (status == BusinessDetailsStatus.success) {
        ref.read(getBusinessDetailsProvider.notifier).getBusinessDetails();

        if (!context.mounted) return;

        context.showDialogWithButton(
          dialogType: DialogType.success,
          title: 'Success',
          body:
              'Business profile ${widget.isUpdating ?? false ? "Updated" : "created"} successfully. '
              '${widget.isUpdating ?? false ? "" : "Let's start by adding service areas."}',
          buttonText: 'OK',
          onPressed: () {
            Navigator.pop(context);

            if (widget.isUpdating ?? false) {
              context.pop();
              ref.invalidate(getBusinessDetailsFutureProvider);
            } else {
              setState(() => _selectedStep = 1);
            }
          },
        );
      } else {
        throw Exception(ref.read(businessDetailsProvider).errorMessage);
      }
    } catch (e) {
      log('Error updating business profile: $e');

      if (!context.mounted) return;

      context.showDialogWithButton(
        dialogType: DialogType.error,
        title: 'Error',
        body: e.toString(),
        buttonText: 'OK',
        onPressed: () {
          Navigator.pop(context);
          ref.read(businessDetailsProvider.notifier).resetError();
        },
      );
    }
  }
}