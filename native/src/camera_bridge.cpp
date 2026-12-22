#include "camera_bridge.h"

#include <gphoto2/gphoto2.h>
#include <gphoto2/gphoto2-camera.h>
#include <gphoto2/gphoto2-context.h>
#include <gphoto2/gphoto2-port-info-list.h>
#include <gphoto2/gphoto2-port-version.h>
#include <gphoto2/gphoto2-version.h>
#include <gphoto2/gphoto2-widget.h>

#include <sys/timex.h>
#include <ctime>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <mutex>
#include <sstream>
#include <iomanip>
#include <filesystem>
#include <fstream>
#include <algorithm>

namespace {

constexpr const char* kBridgeVersion = "1.0.0";
constexpr const char* kTargetVendor = "04a9";
constexpr const char* kNativeLogPath = "/tmp/canon_eos_manager_native.log";

std::mutex g_mutex;
GPContext* g_context = nullptr;
Camera* g_camera = nullptr;
bool g_connected = false;
std::string g_connected_port;
std::string g_connected_model;

int32_t g_last_error_code = CB_OK;
std::string g_last_error_message;
std::string g_last_gp_error;

std::string json_escape(const std::string& input) {
    std::string out;
    out.reserve(input.size() + 16);
    for (unsigned char c : input) {
        switch (c) {
            case '"':  out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\b': out += "\\b"; break;
            case '\f': out += "\\f"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                    out += buf;
                } else {
                    out.push_back(static_cast<char>(c));
                }
        }
    }
    return out;
}

char* dup_cstr(const std::string& s) {
    char* ptr = static_cast<char*>(std::malloc(s.size() + 1));
    if (!ptr) return nullptr;
    std::memcpy(ptr, s.c_str(), s.size() + 1);
    return ptr;
}

std::string map_gp_error_spanish(int gp_rc) {
    switch (gp_rc) {
        case GP_OK:
            return "Operación completada correctamente.";
        case GP_ERROR_IO_USB_CLAIM:
            return "No se pudo reclamar la interfaz USB (GP_ERROR_IO_USB_CLAIM, -53). Detén gvfsd-gphoto2 o gvfs-gphoto2-volume-monitor e inténtalo de nuevo.";
        case GP_ERROR_CAMERA_BUSY:
            return "La cámara está ocupada procesando otra operación PTP.";
        case GP_ERROR_MODEL_NOT_FOUND:
            return "No se encontró ninguna cámara compatible en el bus USB.";
        case GP_ERROR_IO_USB_FIND:
            return "No se localizó ninguna cámara Canon EOS conectada por USB.";
        case GP_ERROR_TIMEOUT:
            return "Tiempo de espera agotado en la comunicación USB/PTP.";
        case GP_ERROR_NOT_SUPPORTED:
            return "Operación o parámetro no soportado por el firmware de la cámara.";
        case GP_ERROR_BAD_PARAMETERS:
            return "Parámetros inválidos enviados a libgphoto2.";
        case GP_ERROR_CORRUPTED_DATA:
            return "Datos PTP corruptos recibidos desde la cámara.";
        default: {
            const char* gp_msg = gp_result_as_string(gp_rc);
            std::ostringstream oss;
            oss << "Error libgphoto2 (" << gp_rc << "): " << (gp_msg ? gp_msg : "Error desconocido");
            return oss.str();
        }
    }
}

void set_error(int32_t code, const std::string& msg, int gp_rc = 0) {
    g_last_error_code = code;
    if (gp_rc == GP_ERROR && !g_last_gp_error.empty()) {
        g_last_error_message = msg + " (" + g_last_gp_error + ")";
    } else {
        g_last_error_message = msg;
        if (gp_rc != 0) {
            const char* s = gp_result_as_string(gp_rc);
            g_last_gp_error = s ? s : "";
        } else {
            g_last_gp_error.clear();
        }
    }
    if (FILE* f = std::fopen(kNativeLogPath, "a")) {
        std::fprintf(f, "[ERR %d] %s | gp=%s\n", g_last_error_code, g_last_error_message.c_str(), g_last_gp_error.c_str());
        std::fclose(f);
    }
}

void log_native(const std::string& msg) {
    if (FILE* f = std::fopen(kNativeLogPath, "a")) {
        std::time_t now = std::time(nullptr);
        struct tm tm_buf;
        localtime_r(&now, &tm_buf);
        char ts[32];
        std::strftime(ts, sizeof(ts), "%H:%M:%S", &tm_buf);
        std::fprintf(f, "[%s] %s\n", ts, msg.c_str());
        std::fclose(f);
    }
}

void clear_error() {
    g_last_error_code = CB_OK;
    g_last_error_message.clear();
    g_last_gp_error.clear();
}

int32_t map_gp_to_cb_code(int gp_rc) {
    if (gp_rc == GP_OK) return CB_OK;
    if (gp_rc == GP_ERROR_IO_USB_CLAIM) return CB_ERR_IO_USB_CLAIM;
    if (gp_rc == GP_ERROR_CAMERA_BUSY) return CB_ERR_CAMERA_BUSY;
    if (gp_rc == GP_ERROR_MODEL_NOT_FOUND) return CB_ERR_MODEL_NOT_FOUND;
    return gp_rc;
}

void context_error_cb(GPContext* /*ctx*/, const char* text, void* /*data*/) {
    if (text && *text) {
        g_last_gp_error = text;
    }
}

void context_status_cb(GPContext* /*ctx*/, const char* /*text*/, void* /*data*/) {
    // Reserved for future status logging.
}

const char* widget_type_name(CameraWidgetType t) {
    switch (t) {
        case GP_WIDGET_WINDOW:  return "WINDOW";
        case GP_WIDGET_SECTION: return "SECTION";
        case GP_WIDGET_TEXT:    return "TEXT";
        case GP_WIDGET_RANGE:   return "RANGE";
        case GP_WIDGET_TOGGLE:  return "TOGGLE";
        case GP_WIDGET_RADIO:   return "RADIO";
        case GP_WIDGET_MENU:    return "MENU";
        case GP_WIDGET_BUTTON:  return "BUTTON";
        case GP_WIDGET_DATE:    return "DATE";
        default:                return "UNKNOWN";
    }
}

std::string widget_to_json(CameraWidget* widget, const std::string& path) {
    CameraWidgetType type;
    gp_widget_get_type(widget, &type);

    const char* name = nullptr;
    const char* label = nullptr;
    const char* info = nullptr;
    int readonly = 0;
    gp_widget_get_name(widget, &name);
    gp_widget_get_label(widget, &label);
    gp_widget_get_info(widget, &info);
    gp_widget_get_readonly(widget, &readonly);

    std::ostringstream oss;
    oss << "{";
    oss << "\"path\":\"" << json_escape(path) << "\",";
    oss << "\"name\":\"" << json_escape(name ? name : "") << "\",";
    oss << "\"label\":\"" << json_escape(label ? label : "") << "\",";
    oss << "\"info\":\"" << json_escape(info ? info : "") << "\",";
    oss << "\"type\":\"" << widget_type_name(type) << "\",";
    oss << "\"readonly\":" << (readonly ? 1 : 0) << ",";

    switch (type) {
        case GP_WIDGET_TEXT: {
            char* val = nullptr;
            if (gp_widget_get_value(widget, &val) == GP_OK && val) {
                oss << "\"value\":\"" << json_escape(val) << "\"";
            } else {
                oss << "\"value\":\"\"";
            }
            break;
        }
        case GP_WIDGET_RADIO:
        case GP_WIDGET_MENU: {
            char* val = nullptr;
            if (gp_widget_get_value(widget, &val) == GP_OK && val) {
                oss << "\"value\":\"" << json_escape(val) << "\",";
            } else {
                oss << "\"value\":\"\",";
            }
            oss << "\"choices\":[";
            int count = gp_widget_count_choices(widget);
            for (int i = 0; i < count; ++i) {
                const char* choice = nullptr;
                if (gp_widget_get_choice(widget, i, &choice) == GP_OK && choice) {
                    if (i > 0) oss << ",";
                    oss << "\"" << json_escape(choice) << "\"";
                }
            }
            oss << "]";
            break;
        }
        case GP_WIDGET_TOGGLE: {
            int val = 0;
            gp_widget_get_value(widget, &val);
            oss << "\"value\":" << (val ? 1 : 0);
            break;
        }
        case GP_WIDGET_DATE: {
            int val = 0;
            gp_widget_get_value(widget, &val);
            oss << "\"value\":" << val;
            break;
        }
        case GP_WIDGET_RANGE: {
            float val = 0.0f, minv = 0.0f, maxv = 0.0f, step = 1.0f;
            gp_widget_get_value(widget, &val);
            gp_widget_get_range(widget, &minv, &maxv, &step);
            oss << "\"value\":" << val << ",\"min\":" << minv << ",\"max\":" << maxv << ",\"step\":" << step;
            break;
        }
        default:
            oss << "\"value\":null";
            break;
    }

    oss << "}";
    return oss.str();
}

void collect_widgets_recursive(CameraWidget* node, const std::string& parent_path, std::vector<std::string>& out_nodes) {
    CameraWidgetType type;
    if (gp_widget_get_type(node, &type) != GP_OK) return;

    const char* name = nullptr;
    gp_widget_get_name(node, &name);
    std::string current_path = parent_path;
    if (name && *name) {
        if (current_path.empty() || current_path.back() != '/') {
            current_path += "/";
        }
        current_path += name;
    }

    if (type != GP_WIDGET_WINDOW && type != GP_WIDGET_SECTION) {
        out_nodes.push_back(widget_to_json(node, current_path));
        return;
    }

    int count = gp_widget_count_children(node);
    for (int i = 0; i < count; ++i) {
        CameraWidget* child = nullptr;
        if (gp_widget_get_child(node, i, &child) == GP_OK && child) {
            collect_widgets_recursive(child, current_path, out_nodes);
        }
    }
}

int find_widget_by_path(CameraWidget* root, const std::string& path, CameraWidget** out_widget) {
    if (!root || path.empty() || !out_widget) return GP_ERROR_BAD_PARAMETERS;
    CameraWidget* current = root;
    std::istringstream iss(path);
    std::string token;
    bool first = true;
    while (std::getline(iss, token, '/')) {
        if (token.empty()) continue;
        if (first) {
            const char* root_name = nullptr;
            gp_widget_get_name(root, &root_name);
            first = false;
            if (root_name && token == root_name) {
                continue;
            }
        }
        CameraWidget* next = nullptr;
        int rc = gp_widget_get_child_by_name(current, token.c_str(), &next);
        if (rc != GP_OK) {
            return rc;
        }
        current = next;
    }
    *out_widget = current;
    return GP_OK;
}

int ensure_init_unlocked() {
    if (!g_context) {
        g_context = gp_context_new();
        if (!g_context) {
            set_error(CB_ERR_OUT_OF_MEMORY, "No se pudo inicializar el contexto de libgphoto2.");
            return CB_ERR_OUT_OF_MEMORY;
        }
        gp_context_set_error_func(g_context, context_error_cb, nullptr);
        gp_context_set_status_func(g_context, context_status_cb, nullptr);
    }
    return CB_OK;
}

std::string build_storage_info_json_unlocked() {
    std::ostringstream oss;
    oss << "[";
    if (!g_camera || !g_connected) {
        oss << "]";
        return oss.str();
    }

    CameraStorageInformation* sinfo = nullptr;
    int count = 0;
    int rc = gp_camera_get_storageinfo(g_camera, &sinfo, &count, g_context);
    if (rc == GP_OK && sinfo && count > 0) {
        for (int i = 0; i < count; ++i) {
            if (i > 0) oss << ",";
            const auto& s = sinfo[i];
            oss << "{";
            oss << "\"basedir\":\"" << json_escape((s.fields & GP_STORAGEINFO_BASE) ? s.basedir : "") << "\",";
            oss << "\"label\":\"" << json_escape((s.fields & GP_STORAGEINFO_LABEL) ? s.label : "") << "\",";
            oss << "\"description\":\"" << json_escape((s.fields & GP_STORAGEINFO_DESCRIPTION) ? s.description : "") << "\",";
            oss << "\"access\":" << static_cast<int>(s.access) << ",";
            oss << "\"capacity_bytes\":" << static_cast<unsigned long long>((s.fields & GP_STORAGEINFO_MAXCAPACITY) ? s.capacitykbytes * 1024ULL : 0ULL) << ",";
            oss << "\"free_bytes\":" << static_cast<unsigned long long>((s.fields & GP_STORAGEINFO_FREESPACEKBYTES) ? s.freekbytes * 1024ULL : 0ULL) << ",";
            oss << "\"free_images\":" << static_cast<long long>((s.fields & GP_STORAGEINFO_FREESPACEIMAGES) ? s.freeimages : -1);
            oss << "}";
        }
        std::free(sinfo);
    }
    oss << "]";
    return oss.str();
}

} // namespace

extern "C" {

CB_API const char* cb_version(void) {
    return kBridgeVersion;
}

CB_API int32_t cb_init(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    int rc = ensure_init_unlocked();
    if (rc == CB_OK) clear_error();
    return rc;
}

CB_API void cb_shutdown(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (g_camera) {
        if (g_connected && g_context) {
            gp_camera_exit(g_camera, g_context);
        }
        gp_camera_unref(g_camera);
        g_camera = nullptr;
    }
    g_connected = false;
    g_connected_port.clear();
    g_connected_model.clear();
    if (g_context) {
        gp_context_unref(g_context);
        g_context = nullptr;
    }
    clear_error();
}

CB_API int32_t cb_get_last_error_code(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    return g_last_error_code;
}

CB_API char* cb_get_last_error_message(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    return dup_cstr(g_last_error_message);
}

CB_API char* cb_get_last_error_json(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    std::ostringstream oss;
    oss << "{"
        << "\"code\":" << g_last_error_code << ","
        << "\"message\":\"" << json_escape(g_last_error_message) << "\","
        << "\"gp_error\":\"" << json_escape(g_last_gp_error) << "\""
        << "}";
    return dup_cstr(oss.str());
}

CB_API void cb_free_string(char* ptr) {
    std::free(ptr);
}

CB_API void cb_free_bytes(CbByteBuffer buf) {
    std::free(buf.data);
}

CB_API char* cb_get_gphoto2_info_json(void) {
    const char** ver = gp_library_version(GP_VERSION_SHORT);
    const char** pver = gp_port_library_version(GP_VERSION_SHORT);
    std::ostringstream oss;
    oss << "{"
        << "\"bridge_version\":\"" << json_escape(kBridgeVersion) << "\","
        << "\"libgphoto2_version\":\"" << json_escape((ver && ver[0]) ? ver[0] : "unknown") << "\","
        << "\"libgphoto2_port_version\":\"" << json_escape((pver && pver[0]) ? pver[0] : "unknown") << "\","
        << "\"target_vid\":\"" << kTargetVendor << "\""
        << "}";
    return dup_cstr(oss.str());
}

CB_API char* cb_list_cameras_json(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (ensure_init_unlocked() != CB_OK) {
        return dup_cstr("[]");
    }

    CameraList* list = nullptr;
    if (gp_list_new(&list) != GP_OK) {
        set_error(CB_ERR_OUT_OF_MEMORY, "No se pudo reservar CameraList.");
        return dup_cstr("[]");
    }

    int count = gp_camera_autodetect(list, g_context);
    std::ostringstream oss;
    oss << "[";
    if (count > 0) {
        for (int i = 0; i < count; ++i) {
            const char* model = nullptr;
            const char* port = nullptr;
            gp_list_get_name(list, i, &model);
            gp_list_get_value(list, i, &port);
            if (i > 0) oss << ",";
            const std::string model_str = model ? model : "";
            const bool is_canon = model_str.find("Canon") != std::string::npos ||
                                  model_str.find("EOS") != std::string::npos;
            oss << "{"
                << "\"model\":\"" << json_escape(model_str) << "\","
                << "\"port\":\"" << json_escape(port ? port : "") << "\","
                << "\"is_canon_eos\":" << (is_canon ? "true" : "false")
                << "}";
        }
    }
    oss << "]";
    gp_list_free(list);
    clear_error();
    return dup_cstr(oss.str());
}

CB_API int32_t cb_connect(const char* port) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (ensure_init_unlocked() != CB_OK) return g_last_error_code;

    if (g_camera) {
        if (g_connected) {
            gp_camera_exit(g_camera, g_context);
        }
        gp_camera_unref(g_camera);
        g_camera = nullptr;
        g_connected = false;
    }

    int rc = gp_camera_new(&g_camera);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    std::string selected_port = port ? port : "";
    std::string selected_model;

    if (!selected_port.empty()) {
        GPPortInfoList* port_list = nullptr;
        if (gp_port_info_list_new(&port_list) == GP_OK &&
            gp_port_info_list_load(port_list) == GP_OK) {
            int p_idx = gp_port_info_list_lookup_path(port_list, selected_port.c_str());
            if (p_idx >= 0) {
                GPPortInfo pinfo;
                if (gp_port_info_list_get_info(port_list, p_idx, &pinfo) == GP_OK) {
                    gp_camera_set_port_info(g_camera, pinfo);
                }
            }
            gp_port_info_list_free(port_list);
        }
    }

    rc = gp_camera_init(g_camera, g_context);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        gp_camera_unref(g_camera);
        g_camera = nullptr;
        return g_last_error_code;
    }

    CameraAbilities abilities;
    if (gp_camera_get_abilities(g_camera, &abilities) == GP_OK) {
        selected_model = abilities.model;
    }
    GPPortInfo info;
    if (gp_camera_get_port_info(g_camera, &info) == GP_OK) {
        char* path = nullptr;
        if (gp_port_info_get_path(info, &path) == GP_OK && path) {
            selected_port = path;
        }
    }

    g_connected = true;
    g_connected_port = selected_port;
    g_connected_model = selected_model;
    clear_error();
    return CB_OK;
}

CB_API int32_t cb_disconnect(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (g_camera) {
        if (g_connected && g_context) {
            gp_camera_exit(g_camera, g_context);
        }
        gp_camera_unref(g_camera);
        g_camera = nullptr;
    }
    g_connected = false;
    g_connected_port.clear();
    g_connected_model.clear();
    clear_error();
    return CB_OK;
}

CB_API int32_t cb_is_connected(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    return g_connected ? 1 : 0;
}

CB_API char* cb_get_summary_json(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return nullptr;
    }

    CameraText summary;
    std::memset(&summary, 0, sizeof(summary));
    int rc = gp_camera_get_summary(g_camera, &summary, g_context);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return nullptr;
    }

    CameraAbilities abilities;
    std::memset(&abilities, 0, sizeof(abilities));
    gp_camera_get_abilities(g_camera, &abilities);

    std::ostringstream oss;
    oss << "{"
        << "\"connected\":true,"
        << "\"port\":\"" << json_escape(g_connected_port) << "\","
        << "\"model\":\"" << json_escape(g_connected_model) << "\","
        << "\"summary_text\":\"" << json_escape(summary.text) << "\","
        << "\"operations\":{"
        << "\"capture_image\":" << ((abilities.operations & GP_OPERATION_CAPTURE_IMAGE) ? "true" : "false") << ","
        << "\"capture_video\":" << ((abilities.operations & GP_OPERATION_CAPTURE_VIDEO) ? "true" : "false") << ","
        << "\"capture_preview\":" << ((abilities.operations & GP_OPERATION_CAPTURE_PREVIEW) ? "true" : "false") << ","
        << "\"config\":" << ((abilities.operations & GP_OPERATION_CONFIG) ? "true" : "false")
        << "},"
        << "\"file_operations\":{"
        << "\"delete\":" << ((abilities.file_operations & GP_FILE_OPERATION_DELETE) ? "true" : "false") << ","
        << "\"preview\":" << ((abilities.file_operations & GP_FILE_OPERATION_PREVIEW) ? "true" : "false")
        << "},"
        << "\"folder_operations\":{"
        << "\"put_file\":" << ((abilities.folder_operations & GP_FOLDER_OPERATION_PUT_FILE) ? "true" : "false")
        << "},"
        << "\"storages\":" << build_storage_info_json_unlocked()
        << "}";

    clear_error();
    return dup_cstr(oss.str());
}

CB_API char* cb_get_config_tree_json(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return nullptr;
    }

    CameraWidget* root = nullptr;
    int rc = gp_camera_get_config(g_camera, &root, g_context);
    if (rc != GP_OK || !root) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return nullptr;
    }

    std::vector<std::string> nodes;
    collect_widgets_recursive(root, "", nodes);
    gp_widget_free(root);

    std::ostringstream oss;
    oss << "[";
    for (size_t i = 0; i < nodes.size(); ++i) {
        if (i > 0) oss << ",";
        oss << nodes[i];
    }
    oss << "]";

    clear_error();
    return dup_cstr(oss.str());
}

CB_API char* cb_get_config_value_json(const char* path) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return nullptr;
    }
    if (!path || !*path) {
        set_error(CB_ERR_INVALID_ARG, "Ruta de configuración vacía.");
        return nullptr;
    }

    CameraWidget* root = nullptr;
    int rc = gp_camera_get_config(g_camera, &root, g_context);
    if (rc != GP_OK || !root) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return nullptr;
    }

    CameraWidget* widget = nullptr;
    rc = find_widget_by_path(root, path, &widget);
    if (rc != GP_OK || !widget) {
        gp_widget_free(root);
        set_error(CB_ERR_WIDGET_NOT_FOUND, std::string("Nodo de configuración no encontrado: ") + path, rc);
        return nullptr;
    }

    std::string json = widget_to_json(widget, path);
    gp_widget_free(root);
    clear_error();
    return dup_cstr(json);
}

CB_API int32_t cb_set_config_string(const char* path, const char* value) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return CB_ERR_NOT_CONNECTED;
    }
    if (!path || !*path || !value) {
        set_error(CB_ERR_INVALID_ARG, "Argumentos inválidos para set_config_string.");
        return CB_ERR_INVALID_ARG;
    }

    CameraWidget* root = nullptr;
    int rc = gp_camera_get_config(g_camera, &root, g_context);
    if (rc != GP_OK || !root) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    CameraWidget* widget = nullptr;
    rc = find_widget_by_path(root, path, &widget);
    if (rc != GP_OK || !widget) {
        gp_widget_free(root);
        set_error(CB_ERR_WIDGET_NOT_FOUND, std::string("Nodo de configuración no encontrado: ") + path, rc);
        return CB_ERR_WIDGET_NOT_FOUND;
    }

    int readonly = 0;
    gp_widget_get_readonly(widget, &readonly);
    if (readonly) {
        gp_widget_free(root);
        set_error(CB_ERR_READ_ONLY, std::string("El nodo es de solo lectura (Readonly: 1): ") + path);
        return CB_ERR_READ_ONLY;
    }

    CameraWidgetType type;
    gp_widget_get_type(widget, &type);
    if (type == GP_WIDGET_TOGGLE) {
        int v = (std::strcmp(value, "1") == 0 || std::strcmp(value, "true") == 0) ? 1 : 0;
        rc = gp_widget_set_value(widget, &v);
    } else if (type == GP_WIDGET_DATE) {
        int v = static_cast<int>(std::strtoll(value, nullptr, 10));
        rc = gp_widget_set_value(widget, &v);
    } else if (type == GP_WIDGET_RANGE) {
        float v = std::strtof(value, nullptr);
        rc = gp_widget_set_value(widget, &v);
    } else {
        rc = gp_widget_set_value(widget, value);
    }

    if (rc != GP_OK) {
        gp_widget_free(root);
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    rc = gp_camera_set_config(g_camera, root, g_context);
    gp_widget_free(root);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    clear_error();
    return CB_OK;
}

CB_API int32_t cb_set_config_int(const char* path, int64_t value) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return CB_ERR_NOT_CONNECTED;
    }
    if (!path || !*path) {
        set_error(CB_ERR_INVALID_ARG, "Ruta de configuración vacía.");
        return CB_ERR_INVALID_ARG;
    }

    CameraWidget* root = nullptr;
    int rc = gp_camera_get_config(g_camera, &root, g_context);
    if (rc != GP_OK || !root) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    CameraWidget* widget = nullptr;
    rc = find_widget_by_path(root, path, &widget);
    if (rc != GP_OK || !widget) {
        gp_widget_free(root);
        set_error(CB_ERR_WIDGET_NOT_FOUND, std::string("Nodo de configuración no encontrado: ") + path, rc);
        return CB_ERR_WIDGET_NOT_FOUND;
    }

    int readonly = 0;
    gp_widget_get_readonly(widget, &readonly);
    if (readonly) {
        gp_widget_free(root);
        set_error(CB_ERR_READ_ONLY, std::string("El nodo es de solo lectura (Readonly: 1): ") + path);
        return CB_ERR_READ_ONLY;
    }

    CameraWidgetType type;
    gp_widget_get_type(widget, &type);
    if (type == GP_WIDGET_RANGE) {
        float fv = static_cast<float>(value);
        rc = gp_widget_set_value(widget, &fv);
    } else if (type == GP_WIDGET_TEXT) {
        std::string s = std::to_string(value);
        rc = gp_widget_set_value(widget, s.c_str());
    } else {
        int iv = static_cast<int>(value);
        rc = gp_widget_set_value(widget, &iv);
    }

    if (rc != GP_OK) {
        gp_widget_free(root);
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    rc = gp_camera_set_config(g_camera, root, g_context);
    gp_widget_free(root);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    clear_error();
    return CB_OK;
}

CB_API char* cb_get_ntp_status_json(void) {
    struct timex tx;
    std::memset(&tx, 0, sizeof(tx));
    int state = adjtimex(&tx);

    bool synced = (state >= 0 && state != TIME_ERROR && (tx.status & STA_UNSYNC) == 0);
    double offset_ms = 0.0;
    if (tx.status & STA_NANO) {
        offset_ms = static_cast<double>(tx.offset) / 1e6;
    } else {
        offset_ms = static_cast<double>(tx.offset) / 1e3;
    }

    std::time_t now = std::time(nullptr);
    struct tm local_tm;
    localtime_r(&now, &local_tm);
    char tz_buf[32] = {0};
    std::strftime(tz_buf, sizeof(tz_buf), "%Z (%z)", &local_tm);

    std::ostringstream oss;
    oss << std::fixed << std::setprecision(3)
        << "{"
        << "\"synced\":" << (synced ? "true" : "false") << ","
        << "\"state\":" << state << ","
        << "\"offset_ms\":" << offset_ms << ","
        << "\"epoch_seconds\":" << static_cast<long long>(now) << ","
        << "\"timezone\":\"" << json_escape(tz_buf) << "\""
        << "}";
    return dup_cstr(oss.str());
}

CB_API int32_t cb_sync_datetime(int32_t mode, int64_t epoch_seconds) {
    // Canon EOS clock sync quirk:
    // - /main/actions/syncdatetime=1 applies UTC time.
    // - By default (CB_TIME_MODE_LOCAL), write the UNIX epoch directly to
    //   /main/settings/datetime without adding/subtracting manual offsets.
    if (mode == CB_TIME_MODE_UTC) {
        return cb_set_config_int("/main/actions/syncdatetime", 1);
    }
    int64_t ts = (epoch_seconds > 0) ? epoch_seconds : static_cast<int64_t>(std::time(nullptr));
    return cb_set_config_int("/main/settings/datetime", ts);
}

CB_API int32_t cb_capture_preview(CbByteBuffer* out_jpeg) {
    if (!out_jpeg) {
        set_error(CB_ERR_INVALID_ARG, "Buffer de salida nulo para Live View.");
        return CB_ERR_INVALID_ARG;
    }
    out_jpeg->data = nullptr;
    out_jpeg->size = 0;

    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return CB_ERR_NOT_CONNECTED;
    }

    CameraFile* file = nullptr;
    int rc = gp_file_new(&file);
    if (rc != GP_OK) {
        set_error(CB_ERR_OUT_OF_MEMORY, "No se pudo crear CameraFile para Live View.", rc);
        return CB_ERR_OUT_OF_MEMORY;
    }

    rc = gp_camera_capture_preview(g_camera, file, g_context);
    if (rc != GP_OK) {
        log_native(std::string("cb_capture_preview -> rc=") + std::to_string(rc));
        gp_file_free(file);
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return g_last_error_code;
    }

    const char* data = nullptr;
    unsigned long size = 0;
    rc = gp_file_get_data_and_size(file, &data, &size);
    if (rc != GP_OK || !data || size == 0) {
        gp_file_free(file);
        set_error(CB_ERR_GENERIC, "El frame de Live View recibido está vacío.", rc);
        return CB_ERR_GENERIC;
    }

    uint8_t* copy = static_cast<uint8_t*>(std::malloc(size));
    if (!copy) {
        gp_file_free(file);
        set_error(CB_ERR_OUT_OF_MEMORY, "Sin memoria para copiar el frame JPEG de Live View.");
        return CB_ERR_OUT_OF_MEMORY;
    }
    std::memcpy(copy, data, size);
    gp_file_free(file);

    out_jpeg->data = copy;
    out_jpeg->size = size;
    clear_error();
    return CB_OK;
}

CB_API char* cb_capture_image_json(const char* save_dir, int32_t keep_on_camera) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return nullptr;
    }

    CameraFilePath cam_path;
    std::memset(&cam_path, 0, sizeof(cam_path));
    int rc = gp_camera_capture(g_camera, GP_CAPTURE_IMAGE, &cam_path, g_context);
    log_native(std::string("cb_capture_only -> rc=") + std::to_string(rc) + " file=" + cam_path.name);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return nullptr;
    }

    std::string local_saved;
    if (save_dir && *save_dir) {
        std::filesystem::create_directories(save_dir);
        std::filesystem::path target = std::filesystem::path(save_dir) / cam_path.name;

        CameraFile* file = nullptr;
        rc = gp_file_new(&file);
        if (rc == GP_OK) {
            rc = gp_camera_file_get(g_camera, cam_path.folder, cam_path.name, GP_FILE_TYPE_NORMAL, file, g_context);
            if (rc == GP_OK) {
                rc = gp_file_save(file, target.c_str());
                if (rc == GP_OK) {
                    local_saved = target.string();
                }
            }
            gp_file_free(file);
        }
        if (rc != GP_OK) {
            set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
            return nullptr;
        }
    }

    if (!keep_on_camera) {
        gp_camera_file_delete(g_camera, cam_path.folder, cam_path.name, g_context);
    }

    std::ostringstream oss;
    oss << "{"
        << "\"folder\":\"" << json_escape(cam_path.folder) << "\","
        << "\"name\":\"" << json_escape(cam_path.name) << "\","
        << "\"local_path\":\"" << json_escape(local_saved) << "\","
        << "\"kept_on_camera\":" << (keep_on_camera ? "true" : "false")
        << "}";

    clear_error();
    return dup_cstr(oss.str());
}

CB_API char* cb_capture_only_json(void) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return nullptr;
    }

    CameraFilePath cam_path;
    std::memset(&cam_path, 0, sizeof(cam_path));
    int rc = gp_camera_capture(g_camera, GP_CAPTURE_IMAGE, &cam_path, g_context);
    log_native(std::string("cb_capture_only -> rc=") + std::to_string(rc) + " file=" + cam_path.name);
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return nullptr;
    }

    std::ostringstream oss;
    oss << "{"
        << "\"folder\":\"" << json_escape(cam_path.folder) << "\","
        << "\"name\":\"" << json_escape(cam_path.name) << "\""
        << "}";

    clear_error();
    return dup_cstr(oss.str());
}

CB_API char* cb_download_file_json(const char* folder, const char* name, const char* save_dir, int32_t keep_on_camera) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_camera || !g_connected) {
        set_error(CB_ERR_NOT_CONNECTED, "No hay ninguna cámara conectada.");
        return nullptr;
    }
    if (!folder || !name || !save_dir || !*save_dir) {
        set_error(CB_ERR_INVALID_ARG, "Parámetros inválidos para descargar fichero.");
        return nullptr;
    }

    std::filesystem::create_directories(save_dir);
    std::filesystem::path target = std::filesystem::path(save_dir) / name;

    CameraFile* file = nullptr;
    int rc = gp_file_new(&file);
    if (rc == GP_OK) {
        rc = gp_camera_file_get(g_camera, folder, name, GP_FILE_TYPE_NORMAL, file, g_context);
        if (rc == GP_OK) {
            rc = gp_file_save(file, target.c_str());
        }
        gp_file_free(file);
    }
    if (rc != GP_OK) {
        set_error(map_gp_to_cb_code(rc), map_gp_error_spanish(rc), rc);
        return nullptr;
    }

    if (!keep_on_camera) {
        gp_camera_file_delete(g_camera, folder, name, g_context);
    }

    std::ostringstream oss;
    oss << "{"
        << "\"folder\":\"" << json_escape(folder) << "\","
        << "\"name\":\"" << json_escape(name) << "\","
        << "\"local_path\":\"" << json_escape(target.string()) << "\","
        << "\"kept_on_camera\":" << (keep_on_camera ? "true" : "false")
        << "}";

    clear_error();
    return dup_cstr(oss.str());
}

CB_API int32_t cb_trigger_autofocus(void) {
    return cb_set_config_int("/main/actions/autofocusdrive", 1);
}

CB_API int32_t cb_drive_manual_focus(const char* step_label) {
    if (!step_label || !*step_label) {
        set_error(CB_ERR_INVALID_ARG, "Paso de enfoque manual vacío.");
        return CB_ERR_INVALID_ARG;
    }
    return cb_set_config_string("/main/actions/manualfocusdrive", step_label);
}

} // extern "C"
