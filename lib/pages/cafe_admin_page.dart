import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'cafe_add_food_page.dart';
import 'login_page.dart';
import 'cafe_dashboard.dart';
import 'historyPage.dart'; // ✅ NEW IMPORT

class CafeAdminPage extends StatelessWidget {
  const CafeAdminPage({super.key});

  void _showEditDialog(
      BuildContext context,
      String docId,
      Map<String, dynamic> data,
      ) {
    final nameController = TextEditingController(text: data['name']);
    final descController =
    TextEditingController(text: data['description']);
    final priceController =
    TextEditingController(text: data['price'].toString());

    String availableTime = data['availableTime'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Food'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Food Name'),
              ),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price'),
              ),
              DropdownButtonFormField<String>(
                value: availableTime,
                decoration:
                const InputDecoration(labelText: 'Available Time'),
                items: const [
                  DropdownMenuItem(value: 'Morning', child: Text('Morning')),
                  DropdownMenuItem(
                      value: 'Morning Break', child: Text('Morning Break')),
                  DropdownMenuItem(
                      value: 'Afternoon', child: Text('Afternoon')),
                  DropdownMenuItem(
                      value: 'Evening Break', child: Text('Evening Break')),
                ],
                onChanged: (value) => availableTime = value!,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('cafe_foods')
                  .doc(docId)
                  .update({
                'name': nameController.text.trim(),
                'description': descController.text.trim(),
                'price': double.parse(priceController.text),
                'availableTime': availableTime,
              });

              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Food updated')),
              );
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cafe Admin'),
        actions: [
          // ➕ Add Food
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CafeAddFoodPage(),
                ),
              );
            },
          ),

          // 📊 Dashboard
          IconButton(
            icon: const Icon(Icons.dashboard),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CafeDashboardPage(),
                ),
              );
            },
          ),

          // 📜 History ✅ ADDED (only new code)
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const HistoryPage(
                    adminEmail: "cafeea@gmail.com",
                  ),
                ),
              );
            },
          ),

          // 🔓 Logout
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
                    (route) => false,
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('cafe_foods')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No food items found'));
          }

          final foods = snapshot.data!.docs;

          return ListView.builder(
            itemCount: foods.length,
            itemBuilder: (context, index) {
              final doc = foods[index];
              final data = doc.data() as Map<String, dynamic>;

              return Card(
                margin: const EdgeInsets.all(10),
                child: ListTile(
                  leading: data['image'] != null
                      ? Image.network(
                    data['image'],
                    width: 60,
                    fit: BoxFit.cover,
                  )
                      : const Icon(Icons.local_cafe),
                  title: Text(
                    data['name'],
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(data['description'] ?? ''),
                      const SizedBox(height: 4),
                      Text(
                        "₹${data['price']} • ${data['availableTime']}",
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.orange),
                        onPressed: () =>
                            _showEditDialog(context, doc.id, data),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          await FirebaseFirestore.instance
                              .collection('cafe_foods')
                              .doc(doc.id)
                              .delete();

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Food deleted')),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}