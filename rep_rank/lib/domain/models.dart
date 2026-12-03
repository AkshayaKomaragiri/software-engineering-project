/// Supabase identity used to scope local storage and synchronization.
class Account {
  const Account({required this.id, this.email});

  final String id;
  final String? email;
}
