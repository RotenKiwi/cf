import 'package:cyverse_app/common/extensions/build_context_extensions.dart';
import 'package:cyverse_app/common/widgets/buttons/app_button_filled.dart';
import 'package:cyverse_app/common/widgets/map_location_viewer.dart';
import 'package:cyverse_app/features/basic_profile/model/address_model.dart';
import 'package:cyverse_app/features/basic_profile/presentations/screens/widgets/additional_details_address.dart';
import 'package:cyverse_app/features/basic_profile/presentations/widgets/add_aditional_user_data_widget.dart';
import 'package:cyverse_app/features/basic_profile/providers/placemaker_future_provider.dart';
import 'package:cyverse_app/features/business_profile/model/service_addresses.dart';
import 'package:cyverse_app/features/dashboard/providers/location_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'dart:async';

import '../../../../data/models/location_data_model.dart';
import '../../../../data/services/dependency_injection/dependency_injection.dart';
import '../../components/search_location.dart';

class AddUserAddressesScreen extends ConsumerStatefulWidget {
  const AddUserAddressesScreen({
    super.key,
    this.bmId,
    this.isFromServiceAddress,
    this.isFromBusinessAddress,
    this.serviceAddresses,
    this.fromCreateOrder,
  });

  final bool? isFromServiceAddress;
  final bool? isFromBusinessAddress;
  final bool? fromCreateOrder;
  final String? bmId;
  final List<Address>? serviceAddresses;

  @override
  ConsumerState<AddUserAddressesScreen> createState() =>
      _AddUserAddressesScreenState();
}

class _AddUserAddressesScreenState
    extends ConsumerState<AddUserAddressesScreen> {
  String addressFromMap = '';
  String city = '';
  String state = '';
  String pin = '';
  String country = '';
  LocationDataModel? locationData;

  bool _hasOpenedSheet = false;
  bool _isMapLoaded = false;
  Timer? _debounceTimer;
  
  // Performance optimization: Use ValueNotifier for frequently changing values
  final ValueNotifier<bool> _isLoadingAddress = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    // Defer heavy operations to avoid blocking the UI
    _initializeScreenAsync();
  }

  void _initializeScreenAsync() {
    // Use post frame callback to ensure UI is built first
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Delay map loading to improve initial render performance
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          setState(() {
            _isMapLoaded = true;
          });
        }
      });

      // Handle create order flow asynchronously
      _handleCreateOrderFlow();
    });
  }

  void _handleCreateOrderFlow() async {
    if (!(widget.fromCreateOrder ?? false)) return;

    try {
      final placemark = ref.read(placemarkFutureProvider);
      final position = ref.read(positionProvider);

      if (placemark.hasValue && !_hasOpenedSheet) {
        _hasOpenedSheet = true;

        final snapshot = placemark.value!;
        final lat = (position?.latitude ?? 18.558006).toString();
        final lng = (position?.longitude ?? 73.807518).toString();
        final address =
            "${snapshot.name ?? ''}, ${snapshot.locality ?? ''}, ${snapshot.administrativeArea ?? ''}, ${snapshot.country ?? ''}, ${snapshot.postalCode ?? ''}";

        // Add small delay to ensure smooth transition
        await Future.delayed(const Duration(milliseconds: 500));
        
        if (mounted) {
          await showAdditonalDetailsBottomSheet(
            context,
            address,
            lat: lat,
            lng: lng,
            city: snapshot.locality,
            state: snapshot.administrativeArea,
            pin: snapshot.postalCode,
            country: snapshot.country,
          );
        }
      }
    } catch (e) {
      // Handle error gracefully
      debugPrint('Error in create order flow: $e');
    }
  }

  void _onSearchTextChanged(String text) {
    // Debounce search to improve performance
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted && text.isNotEmpty) {
        _performSearch(text);
      }
    });
  }

  Future<List<LocationDataModel>> _performSearch(String text) async {
    _isLoadingAddress.value = true;
    try {
      final results = await Dependency.googleMap.searchbyText(text);
      return results;
    } catch (e) {
      debugPrint('Search error: $e');
      return [];
    } finally {
      _isLoadingAddress.value = false;
    }
  }

  void _onLocationSelected(LocationDataModel data) {
    context.hideKeyboard();
    
    // Update location state
    ref.read(mapPickedLocationProvider.notifier).state = LatLng(
        data.geometry.location.lat, data.geometry.location.lng);
    
    ref.read(positionProvider.notifier).state = Position(
      latitude: data.geometry.location.lat,
      longitude: data.geometry.location.lng,
      timestamp: DateTime.now(),
      accuracy: 0,
      altitude: 0,
      heading: 0,
      speed: 0,
      speedAccuracy: 0,
      headingAccuracy: 0,
      altitudeAccuracy: 0,
    );
    
    locationData = data;
    addressFromMap = "${data.name}, ${data.formattedAddress}";
    
    // Use setState only when necessary
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _isLoadingAddress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(
          widget.isFromServiceAddress ?? false
              ? 'Add service address'
              : widget.isFromBusinessAddress ?? false
                  ? 'Add business address'
                  : 'Confirm user address',
          style: context.textTheme.headlineLarge,
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // Search Section
            _buildSearchSection(),
            
            // Map Section - Load lazily
            _buildMapSection(),
            
            // Address Display Section
            _buildAddressSection(),
            
            // Action Button
            _buildActionButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.all(10.0),
      child: ValueListenableBuilder<bool>(
        valueListenable: _isLoadingAddress,
        builder: (context, isLoading, child) {
          return SearchLocation(
            maxHeight: context.height * 0.6,
            onTextChange: (text) async {
              _onSearchTextChanged(text);
              return _performSearch(text);
            },
            onSelected: _onLocationSelected,
          );
        },
      ),
    );
  }

  Widget _buildMapSection() {
    final position = ref.watch(positionProvider);
    
    return Center(
      child: SizedBox(
        height: context.height * 0.4,
        width: context.width * 0.95,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: _isMapLoaded
              ? MapLocationViewer(
                  location: LatLng(
                    position?.latitude ?? 18.558006,
                    position?.longitude ?? 73.807518,
                  ),
                  zoom: 15,
                  radius: 0,
                  scrollGesturesEnabled: true,
                  zoomControlsEnabled: true,
                  zoomGesturesEnabled: true,
                  compassEnabled: true,
                  myLocationButtonEnabled: true,
                )
              : Container(
                  color: Colors.grey[300],
                  child: const Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildAddressSection() {
    final AsyncValue<Placemark> placemaker = ref.watch(placemarkFutureProvider);
    
    return placemaker.when(
      data: (snapshot) {
        addressFromMap =
            "${locationData?.name ?? snapshot.name ?? ''},${locationData?.formattedAddress ?? "${snapshot.name ?? ''}, ${snapshot.locality ?? ''}, ${snapshot.administrativeArea ?? ''}, ${snapshot.country ?? ''}, ${snapshot.postalCode ?? ''}"}";
        city = snapshot.locality ?? '';
        state = snapshot.administrativeArea ?? '';
        pin = snapshot.postalCode ?? '';
        country = snapshot.country ?? '';

        return Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(width: 20),
                  Icon(
                    Icons.location_on,
                    color: context.theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: context.width * 0.8,
                          child: Text(
                            locationData?.name ?? snapshot.name ?? '',
                            style: context.textTheme.headlineLarge!.copyWith(
                                color: context.theme.colorScheme.primary),
                          ),
                        ),
                        Text(
                          locationData?.formattedAddress ??
                              "${snapshot.locality ?? ''}, ${snapshot.administrativeArea ?? ''}, ${snapshot.country ?? ''}, ${snapshot.postalCode ?? ''}",
                          style: context.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Divider(color: context.theme.highlightColor),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
      error: (err, stk) {
        return const Padding(
          padding: EdgeInsets.all(8.0),
          child: Center(
            child: Text('Failed to load address'),
          ),
        );
      },
      loading: () {
        return const Padding(
          padding: EdgeInsets.all(8.0),
          child: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }

  Widget _buildActionButton() {
    final position = ref.watch(positionProvider);
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: AppButtonFilled(
        title: 'Add additional details',
        onTap: () async {
          final isFromServiceAddress = widget.isFromServiceAddress ?? false;
          final isFromBusinessAddress = widget.isFromBusinessAddress ?? false;
          
          final value = await showAdditonalDetailsBottomSheet(
            context,
            addressFromMap,
            lat: (position?.latitude ?? 18.558006).toString(),
            lng: (position?.longitude ?? 73.807518).toString(),
            city: city,
            state: state,
            pin: pin,
            country: country,
            isFromServiceAddress: isFromServiceAddress,
            isFromBusinessAddress: isFromBusinessAddress,
            serviceAddresses: widget.serviceAddresses,
            bmId: widget.bmId,
          );
          
          if (value != null && context.mounted) {
            context.pop(value);
          }
        },
      ),
    );
  }
}