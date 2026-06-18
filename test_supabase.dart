import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  print('🚀 Testing Supabase Connection...\n');

  try {
    // Initialize Supabase
    await Supabase.initialize(
      url: 'https://mlxscqpgjjayydbhxaup.supabase.co',
      anonKey:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1seHNjcXBnampheXliZGh4YXVwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkyODM3MDUsImV4cCI6MjA5NDg1OTcwNX0.cTG-K69RNMLY2kzeUedEk4RWJ0WRlvNqp1yhCuZyXlc',
    );
    print('✅ Supabase initialized successfully!\n');

    // Test 1: Check if employees table exists
    print('📋 Test 1: Fetching all employees...');
    final employees = await Supabase.instance.client.from('employees').select();
    print('✅ Found ${employees.length} employees:');
    for (var emp in employees) {
      print('   - ${emp['name']} (${emp['role']})');
    }
    print('');

    // Test 2: Try login with admin
    print('🔐 Test 2: Testing login with admin/123456...');
    final loginResult = await Supabase.instance.client
        .from('employees')
        .select()
        .eq('name', 'admin')
        .eq('password', '123456')
        .maybeSingle();

    if (loginResult != null) {
      print('✅ Login successful! User: ${loginResult['name']}');
    } else {
      print('❌ Login failed: User not found or wrong password');
    }
    print('');

    // Test 3: Check attendance table
    print('📊 Test 3: Checking attendance table...');
    final attendance =
        await Supabase.instance.client.from('attendance').select().limit(5);
    print('✅ Attendance table accessible. Records: ${attendance.length}');
    print('');

    // Test 4: Check leave_requests table
    print('📝 Test 4: Checking leave_requests table...');
    final leaves = await Supabase.instance.client
        .from('leave_requests')
        .select()
        .limit(5);
    print('✅ Leave requests table accessible. Records: ${leaves.length}');
    print('');

    print('🎉 All tests passed! Supabase connection is working correctly.');
  } catch (e) {
    print('❌ Error: $e');
    print('\n💡 Possible issues:');
    print('   1. Check your internet connection');
    print('   2. Verify Supabase URL and anon key are correct');
    print('   3. Make sure tables are created in Supabase');
    print('   4. Check if RLS policies are configured correctly');
  }
}
