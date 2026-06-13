import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';

class CafeAddFoodPage extends StatefulWidget {
  const CafeAddFoodPage({super.key});

  @override
  State<CafeAddFoodPage> createState() => _CafeAddFoodPageState();
}

class _CafeAddFoodPageState extends State<CafeAddFoodPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();

  XFile? _imageFile;
  bool _loading = false;

  final picker = ImagePicker();

  // 🔴 Cloudinary
  final String cloudName = "darseohzj";
  final String uploadPreset = "flutter_food_upload";

  // 🕒 Available time — default is All Time Available
  String _availableTime = "All Time Available";

  // 🥦 Food Type
  String _foodType = "Veg";

  // ✅ Category checkboxes
  bool _isSnack = false;
  bool _isJuice = false;

  static const List<String> timeOptions = [
    "All Time Available", // ✅ First option
    "Morning",
    "Morning Break",
    "Afternoon",
    "Evening Break",
  ];

  static const List<String> foodTypeOptions = ["Veg", "Non-Veg"];

  // ✅ Derive category string from checkboxes
  String get _category {
    if (_isSnack && _isJuice) return "Snacks & Juices";
    if (_isSnack) return "Snacks";
    if (_isJuice) return "Juices";
    return "Food";
  }

  Future<void> pickImage() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _imageFile = picked);
    }
  }

  Future<String?> uploadToCloudinary(XFile image) async {
    final url =
    Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/image/upload");

    final request = http.MultipartRequest("POST", url)
      ..fields['upload_preset'] = uploadPreset;

    if (kIsWeb) {
      final bytes = await image.readAsBytes();
      request.files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: image.name,
      ));
    } else {
      request.files.add(await http.MultipartFile.fromPath('file', image.path));
    }

    final response = await request.send();
    final resBody = await response.stream.bytesToString();
    final data = jsonDecode(resBody);

    if (response.statusCode == 200) {
      return data['secure_url'];
    } else {
      debugPrint("Upload error: $data");
      return null;
    }
  }

  Future<void> addFood() async {
    if (!_formKey.currentState!.validate() || _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Fill all fields & select image")),
      );
      return;
    }

    setState(() => _loading = true);

    final imageUrl = await uploadToCloudinary(_imageFile!);

    if (imageUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Image upload failed")),
      );
      setState(() => _loading = false);
      return;
    }

    await FirebaseFirestore.instance.collection('cafe_foods').add({
      'name': _nameController.text.trim(),
      'description': _descController.text.trim(),
      'price': double.parse(_priceController.text),
      'availableTime': _availableTime,
      'foodType': _foodType,
      'category': _category,
      'isSnack': _isSnack,
      'isJuice': _isJuice,
      'image': imageUrl,
      'createdAt': Timestamp.now(),
    });

    // ✅ Reset all fields
    setState(() {
      _imageFile = null;
      _loading = false;
      _availableTime = "All Time Available"; // ✅ Reset to default
      _foodType = "Veg";
      _isSnack = false;
      _isJuice = false;
    });

    _nameController.clear();
    _priceController.clear();
    _descController.clear();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Cafe food added successfully")),
      );
    }
  }

  Widget _buildImagePreview() {
    if (_imageFile == null) {
      return const Icon(Icons.add_a_photo, size: 40);
    }
    if (kIsWeb) {
      return Image.network(_imageFile!.path, fit: BoxFit.cover);
    } else {
      return Image.file(File(_imageFile!.path), fit: BoxFit.cover);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add Cafe Food")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 📷 Image Picker
              GestureDetector(
                onTap: pickImage,
                child: Container(
                  height: 180,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: _buildImagePreview(),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 🍽️ Food Name
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: "Food Name"),
                validator: (v) => v!.isEmpty ? "Enter food name" : null,
              ),
              const SizedBox(height: 16),

              // 📝 Description
              TextFormField(
                controller: _descController,
                decoration: const InputDecoration(labelText: "Description"),
                maxLines: 3,
                validator: (v) => v!.isEmpty ? "Enter description" : null,
              ),
              const SizedBox(height: 16),

              // 💰 Price
              TextFormField(
                controller: _priceController,
                decoration: const InputDecoration(labelText: "Price"),
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? "Enter price" : null,
              ),
              const SizedBox(height: 16),

              // 🕒 Available Time Dropdown
              DropdownButtonFormField<String>(
                value: _availableTime,
                decoration: const InputDecoration(labelText: "Available Time"),
                items: timeOptions
                    .map<DropdownMenuItem<String>>(
                      (String time) => DropdownMenuItem<String>(
                    value: time,
                    child: Row(
                      children: [
                        Icon(
                          time == "All Time Available"
                              ? Icons.access_time_filled
                              : Icons.schedule,
                          size: 16,
                          color: time == "All Time Available"
                              ? Colors.blue
                              : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: TextStyle(
                            fontWeight: time == "All Time Available"
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: time == "All Time Available"
                                ? Colors.blue
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _availableTime = value);
                },
              ),
              const SizedBox(height: 16),

              // 🥦 Food Type Dropdown
              DropdownButtonFormField<String>(
                value: _foodType,
                decoration: const InputDecoration(labelText: "Food Type"),
                items: foodTypeOptions
                    .map<DropdownMenuItem<String>>(
                      (String type) => DropdownMenuItem<String>(
                    value: type,
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 14,
                          color: type == "Veg" ? Colors.green : Colors.red,
                        ),
                        const SizedBox(width: 8),
                        Text(type),
                      ],
                    ),
                  ),
                )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _foodType = value);
                },
              ),
              const SizedBox(height: 20),

              // ✅ Category Checkboxes
              const Text(
                "Category",
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    // 🍿 Snacks
                    CheckboxListTile(
                      value: _isSnack,
                      onChanged: (val) =>
                          setState(() => _isSnack = val ?? false),
                      title: const Row(
                        children: [
                          Text("🍿 "),
                          Text("Snacks"),
                        ],
                      ),
                      subtitle: const Text(
                        "Chips, fries, biscuits, etc.",
                        style: TextStyle(fontSize: 12),
                      ),
                      activeColor: Colors.orange,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    Divider(height: 1, color: Colors.grey.shade300),

                    // 🧃 Juices
                    CheckboxListTile(
                      value: _isJuice,
                      onChanged: (val) =>
                          setState(() => _isJuice = val ?? false),
                      title: const Row(
                        children: [
                          Text("🧃 "),
                          Text("Juices"),
                        ],
                      ),
                      subtitle: const Text(
                        "Fresh juice, shakes, drinks, etc.",
                        style: TextStyle(fontSize: 12),
                      ),
                      activeColor: Colors.green,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ],
                ),
              ),

              // ✅ Live category preview
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.label_outline,
                      size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Text(
                    "Will be saved as: $_category",
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 🚀 Submit Button
              _loading
                  ? const Center(child: CircularProgressIndicator())
                  : SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: addFood,
                  child: const Text("Add Cafe Food"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}