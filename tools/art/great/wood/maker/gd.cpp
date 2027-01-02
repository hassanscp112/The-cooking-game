// The maker as a class of the engine, WoodMaker: take(which, bytes) fills the land, make(x, z, what) gives one piece as bytes (see maker.h, Out).
// Written straight on the engine's own C interface, without godot-cpp: two functions need no more. make may be called from several threads at once.
#include "maker.h"
#include "gdextension_interface.h"
typedef int64_t i64;
#ifdef _WIN32
#define OUTSIDE extern "C" __declspec(dllexport)
#else
#define OUTSIDE extern "C" __attribute__((visibility("default")))
#endif

bool land_take(Land *l, int which, const u8 *b, size_t n);

static GDExtensionInterfaceGetProcAddress ask;
static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars new_name;
static GDExtensionInterfaceStringNewWithLatin1Chars new_string;
static GDExtensionInterfacePackedByteArrayOperatorIndex bytes_at;
static GDExtensionInterfacePackedByteArrayOperatorIndexConst bytes_of;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbConstructObject3 construct;
static GDExtensionInterfaceVariantNewNil new_nil;
static GDExtensionPtrBuiltInMethod size_of, resize;
static GDExtensionPtrConstructor new_bytes;
static GDExtensionPtrDestructor free_bytes;
static GDExtensionVariantFromTypeConstructorFunc from_bytes;
static GDExtensionTypeFromVariantConstructorFunc to_bytes, to_int;

struct Name { u64 p = 0; Name(const char *s) { new_name(&p, s, 1); } operator void *() { return &p; } };      // a StringName that stays
struct Bytes { u64 p[2] = {0, 0}; Bytes() { new_bytes(p, nullptr); } ~Bytes() { free_bytes(p); } };

static void take(void *land, const void *bytes, i64 which) {
	i64 n = 0; size_of((void *)bytes, nullptr, &n, 0);
	if (n > 0) land_take((Land *)land, (int)which, bytes_of(bytes, 0), (size_t)n);
}

static void make(void *land, i64 x, i64 z, i64 what, void *into) {
	Maker m(*(const Land *)land, (int)x, (int)z); std::vector<u8> v = m.make((int)what);
	i64 n = (i64)v.size(), ok; const void *a[1] = {&n}; resize(into, a, &ok, 1); memcpy(bytes_at(into, 0), v.data(), v.size());
}

static void take_ptr(void *, void *l, const GDExtensionConstTypePtr *a, void *) { take(l, a[1], *(const i64 *)a[0]); }
static void make_ptr(void *, void *l, const GDExtensionConstTypePtr *a, void *r) { make(l, *(const i64 *)a[0], *(const i64 *)a[1], *(const i64 *)a[2], r); }

static bool wrong(GDExtensionInt n, int wants, GDExtensionCallError *e) { if (n == wants) return false; e->error = n < wants ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS; e->expected = wants; return true; }
static void take_any(void *, void *l, const GDExtensionConstVariantPtr *a, GDExtensionInt n, void *r, GDExtensionCallError *e) {
	new_nil(r); if (wrong(n, 2, e)) return;
	i64 w; to_int(&w, (void *)a[0]); u64 b[2]; to_bytes(b, (void *)a[1]); take(l, b, w); free_bytes(b);
}
static void make_any(void *, void *l, const GDExtensionConstVariantPtr *a, GDExtensionInt n, void *r, GDExtensionCallError *e) {
	if (wrong(n, 3, e)) { new_nil(r); return; }
	i64 v[3]; for (int k = 0; k < 3; k++) to_int(&v[k], (void *)a[k]); Bytes b; make(l, v[0], v[1], v[2], b.p); from_bytes(r, b.p);
}

static GDExtensionObjectPtr born(void *, GDExtensionBool) {
	static Name parent("RefCounted"), own("WoodMaker"); GDExtensionObjectPtr o = construct(parent); set_instance(o, own, new Land()); return o;
}
static void gone(void *, void *l) { delete (Land *)l; }

static void method(const char *name, GDExtensionClassMethodCall any, GDExtensionClassMethodPtrCall ptr, std::vector<std::pair<GDExtensionVariantType, const char *>> args, bool gives) {
	static Name own("WoodMaker"), none(""); static u64 nothing = 0; if (!nothing) new_string(&nothing, "");
	Name n(name); std::vector<Name> names; for (auto &a : args) names.emplace_back(a.second);
	std::vector<GDExtensionPropertyInfo> p; std::vector<GDExtensionClassMethodArgumentMetadata> meta(args.size(), GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE);
	for (size_t k = 0; k < args.size(); k++) p.push_back({args[k].first, names[k], none, 0, &nothing, 6});
	GDExtensionPropertyInfo back = {GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, none, none, 0, &nothing, 6};
	GDExtensionClassMethodInfo m = {}; m.name = n; m.call_func = any; m.ptrcall_func = ptr; m.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT; m.has_return_value = gives; m.return_value_info = &back;
	m.argument_count = (u32)args.size(); m.arguments_info = p.data(); m.arguments_metadata = meta.data();
	((GDExtensionInterfaceClassdbRegisterExtensionClassMethod)ask("classdb_register_extension_class_method"))(library, own, &m);
}

static void begin(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	auto of = [](const char *n) { return ask(n); };
	new_name = (GDExtensionInterfaceStringNameNewWithLatin1Chars)of("string_name_new_with_latin1_chars"); new_string = (GDExtensionInterfaceStringNewWithLatin1Chars)of("string_new_with_latin1_chars");
	bytes_at = (GDExtensionInterfacePackedByteArrayOperatorIndex)of("packed_byte_array_operator_index"); bytes_of = (GDExtensionInterfacePackedByteArrayOperatorIndexConst)of("packed_byte_array_operator_index_const");
	set_instance = (GDExtensionInterfaceObjectSetInstance)of("object_set_instance"); construct = (GDExtensionInterfaceClassdbConstructObject3)of("classdb_construct_object3"); new_nil = (GDExtensionInterfaceVariantNewNil)of("variant_new_nil");
	auto built = (GDExtensionInterfaceVariantGetPtrBuiltinMethod)of("variant_get_ptr_builtin_method"); const auto B = GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY;
	size_of = built(B, Name("size"), 3173160232); resize = built(B, Name("resize"), 848867239);
	new_bytes = ((GDExtensionInterfaceVariantGetPtrConstructor)of("variant_get_ptr_constructor"))(B, 0); free_bytes = ((GDExtensionInterfaceVariantGetPtrDestructor)of("variant_get_ptr_destructor"))(B);
	from_bytes = ((GDExtensionInterfaceGetVariantFromTypeConstructor)of("get_variant_from_type_constructor"))(B);
	auto to = (GDExtensionInterfaceGetVariantToTypeConstructor)of("get_variant_to_type_constructor"); to_bytes = to(B); to_int = to(GDEXTENSION_VARIANT_TYPE_INT);
	GDExtensionClassCreationInfo6 c = {}; c.is_exposed = 1; c.create_instance_func = born; c.free_instance_func = gone;
	((GDExtensionInterfaceClassdbRegisterExtensionClass6)of("classdb_register_extension_class6"))(library, Name("WoodMaker"), Name("RefCounted"), &c);
	const auto I = GDEXTENSION_VARIANT_TYPE_INT;
	method("take", take_any, take_ptr, {{I, "which"}, {B, "bytes"}}, false); method("make", make_any, make_ptr, {{I, "x"}, {I, "z"}, {I, "what"}}, true);
}
static void end(void *, GDExtensionInitializationLevel level) {
	if (level == GDEXTENSION_INITIALIZATION_SCENE) ((GDExtensionInterfaceClassdbUnregisterExtensionClass)ask("classdb_unregister_extension_class"))(library, Name("WoodMaker"));
}

OUTSIDE GDExtensionBool wood_maker(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *i) {
	ask = get; library = lib; i->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE; i->initialize = begin; i->deinitialize = end; return 1;
}
