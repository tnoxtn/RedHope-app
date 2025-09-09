import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/services/auth_service.dart';

class RequestPage extends StatefulWidget {
  const RequestPage({super.key});

  @override
  State<RequestPage> createState() => _RequestPageState();
}

class _RequestPageState extends State<RequestPage> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  final _patientNameController = TextEditingController();
  final _contactNumberController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedBloodType;
  String? _selectedBloodGroup;
  String? _selectedUnits;
  DateTime? _requiredDate;
  Position? _locationPosition;
  bool _isCritical = false;
  bool _isSubmitting = false;

  final List<String> _bloodTypes = ['Whole Blood', 'Platelets', 'Plasma'];
  final List<String> _bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
  final List<String> _unitOptions = List.generate(10, (index) => '${index + 1} Unit${index == 0 ? '' : 's'}');

  @override
  void dispose() {
    _patientNameController.dispose();
    _contactNumberController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _requiredDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && picked != _requiredDate) {
      setState(() {
        _requiredDate = picked;
      });
    }
  }

  Future<void> _getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showErrorSnackBar('Location services are disabled.');
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showErrorSnackBar('Location permissions are denied.');
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showErrorSnackBar('Location permissions are permanently denied.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });
    try {
      final position = await Geolocator.getCurrentPosition();
      setState(() {
        _locationPosition = position;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location selected successfully!')),
        );
      }
    } catch (e) {
      _showErrorSnackBar('Failed to get location: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _submitRequest() async {
    if (_formKey.currentState!.validate() && _locationPosition != null) {
      setState(() {
        _isSubmitting = true;
      });

      try {
        await _authService.createBloodRequest(
          patientName: _patientNameController.text,
          contactNumber: _contactNumberController.text,
          bloodType: _selectedBloodType!,
          bloodGroup: _selectedBloodGroup!,
          units: _selectedUnits!,
          requiredDate: _requiredDate!,
          position: _locationPosition!,
          isCritical: _isCritical,
          notes: _notesController.text,
        );
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Blood request submitted successfully!')),
          );
        }
      } catch (e) {
        _showErrorSnackBar('Failed to submit request: $e');
      } finally {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
        }
      }
    } else if (_locationPosition == null) {
      _showErrorSnackBar('Please select your location before submitting.');
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Request For Blood',
          style: TextStyle(color: colors.text, fontFamily: "SGR"),
        ),
        centerTitle: true,
        backgroundColor: colors.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.icon),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: s.wp(0.05), vertical: s.hp(0.02)),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDropdown(_bloodTypes, 'Select Blood Type', (val) => setState(() => _selectedBloodType = val), s, colors),
              SizedBox(height: s.hp(0.015)),
              _buildTextField(_patientNameController, 'Patient Name', s, colors),
              SizedBox(height: s.hp(0.015)),
              _buildTextField(_contactNumberController, 'Contact Number', s, colors, keyboardType: TextInputType.phone),
              SizedBox(height: s.hp(0.015)),
              _buildDropdown(_bloodGroups, 'Select Blood Group', (val) => setState(() => _selectedBloodGroup = val), s, colors),
              SizedBox(height: s.hp(0.015)),
              _buildPicker(
                text: _requiredDate == null ? 'Required Date' : DateFormat('dd MMMM, yyyy').format(_requiredDate!),
                icon: Icons.calendar_today_outlined,
                onTap: () => _selectDate(context),
                s: s,
                colors: colors,
              ),
              SizedBox(height: s.hp(0.015)),
              _buildDropdown(_unitOptions, 'Select Units', (val) => setState(() => _selectedUnits = val), s, colors),
              SizedBox(height: s.hp(0.015)),
              _buildPicker(
                text: _locationPosition == null ? 'Select Location' : 'Location Selected!',
                icon: Icons.location_on_outlined,
                onTap: _getLocation,
                s: s,
                colors: colors,
              ),
              SizedBox(height: s.hp(0.015)),
              _buildTextField(_notesController, 'Additional Note (Optional)', s, colors, maxLines: 4, isOptional: true),
              SizedBox(height: s.hp(0.015)),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: s.h * 0.08,
                      padding: EdgeInsets.symmetric(horizontal: s.wp(0.05), vertical: s.hp(0.01)),
                      decoration: BoxDecoration(
                        color: colors.off,
                        borderRadius: BorderRadius.circular(s.rad(0.03)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Critical',
                            style: TextStyle(
                              color: colors.text,
                              fontSize: s.sp(0.022),
                              fontWeight: FontWeight.w500,
                              fontFamily: "SGR",
                            ),
                          ),
                          Switch(
                            value: _isCritical,
                            onChanged: (val) => setState(() => _isCritical = val),
                            activeColor: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: s.wp(0.04)),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submitRequest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.textFieldBG,
                        foregroundColor: colors.onPrimary,
                        padding: EdgeInsets.symmetric(vertical: s.hp(0.028)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(s.rad(0.03)),
                        ),
                      ),
                      child: _isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                              'Send Request',
                              style: TextStyle(
                                fontSize: s.sp(0.022),
                                fontWeight: FontWeight.bold,
                                fontFamily: "SGR",
                                color: colors.text
                              ),
                            ),
                    ),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, S s, AppPalette colors,
      {TextInputType? keyboardType, int maxLines = 1, bool isOptional = false}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: TextStyle(color: colors.text, fontSize: s.sp(0.022), fontFamily: "SGR"),
      decoration: _inputDecoration(hint, null, s, colors),
      validator: (value) {
        if (!isOptional && (value == null || value.isEmpty)) {
          return 'This field cannot be empty';
        }
        return null;
      },
    );
  }

  Widget _buildDropdown(List<String> items, String hint, ValueChanged<String?> onChanged, S s, AppPalette colors) {
    return DropdownButtonFormField<String>(
      decoration: _inputDecoration(hint, null, s, colors),
      hint: Text(hint, style: TextStyle(color: colors.textMuted, fontFamily: "SGR")),
      items: items.map((String value) {
        return DropdownMenuItem<String>(
          value: value,
          child: Text(value, style: const TextStyle(fontFamily: "SGR")),
        );
      }).toList(),
      onChanged: onChanged,
      validator: (value) => value == null ? 'Please select an option' : null,
      borderRadius: BorderRadius.circular(s.rad(0.05)), // curvy edges
    );
  }

  Widget _buildPicker(
      {required String text,
      required IconData icon,
      required VoidCallback onTap,
      required S s,
      required AppPalette colors}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: s.wp(0.04), vertical: s.hp(0.022)),
        decoration: BoxDecoration(
          color: colors.off,
          borderRadius: BorderRadius.circular(s.rad(0.05)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              text,
              style: TextStyle(
                color: text.contains('Select') || text.contains('Required') ? colors.textMuted : colors.text,
                fontSize: s.sp(0.022),
                fontFamily: "SGR",
              ),
            ),
            Icon(icon, color: colors.textMuted),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData? suffixIcon, S s, AppPalette colors) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: colors.textMuted, fontSize: s.sp(0.022), fontFamily: "SGR"),
      filled: true,
      fillColor: colors.off,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(s.rad(0.05)),
        borderSide: BorderSide.none,
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: s.wp(0.04), vertical: s.hp(0.022)),
      suffixIcon: suffixIcon != null ? Icon(suffixIcon, color: colors.textMuted) : null,
    );
  }
}