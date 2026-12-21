// Only the plug-in factory is fake. Exercise IOKit's real destroy path and
// the same private reader used for both selected drives and SSD fallback.
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>
#include <stdio.h>

static enum { success, createFailure, queryFailure, readFailure } scenario;
static int active, interfaces, stops, releases;
static uint16_t temperature = 310;

static IOReturn read_data(void *self, NVMeSMARTData *data) {
    data->TEMPERATURE = temperature;
    return scenario == readFailure ? kIOReturnOffline : KERN_SUCCESS;
}

static ULONG release_smart(void *self) {
    --interfaces;
    return 0;
}

static HRESULT query(void *self, REFIID iid, LPVOID *out) {
    if (scenario == queryFailure) return E_NOINTERFACE;
    static IONVMeSMARTInterface smart = { .Release = release_smart, .SMARTReadData = read_data };
    static IONVMeSMARTInterface *interface = &smart;
    *out = &interface;
    ++interfaces;
    return S_OK;
}

static IOReturn stop(void *self) {
    if (interfaces != 0 || !active) return kIOReturnBusy;
    active = 0;
    ++stops;
    return KERN_SUCCESS;
}

static ULONG release_plugin(void *self) {
    ++releases;
    return 0;
}

static kern_return_t create_plugin(io_service_t service, CFUUIDRef type, CFUUIDRef iid,
                                   IOCFPlugInInterface ***out, SInt32 *score) {
    if (active || scenario == createFailure) return kIOReturnNoResources;
    static IOCFPlugInInterface plugin = { .QueryInterface = query, .Release = release_plugin, .Stop = stop };
    static IOCFPlugInInterface *interface = &plugin;
    active = 1;
    *out = &interface;
    return KERN_SUCCESS;
}

#define IOCreatePlugInInterfaceForService create_plugin
#include "../../Sources/AppleSMC/AppleSMC.c"

#define CHECK(condition) do { if (!(condition)) { fprintf(stderr, "Failed: %s\n", #condition); return 1; } } while (0)

int main(void) {
    uint16_t kelvin = 0;
    CHECK(nvme_smart_temperature(1, &kelvin) == KERN_SUCCESS && kelvin == 310);
    temperature = 315;
    CHECK(nvme_smart_temperature(1, &kelvin) == KERN_SUCCESS && kelvin == 315);
    CHECK(stops == 2 && releases == 2 && interfaces == 0);

    kelvin = 0;
    scenario = createFailure;
    CHECK(nvme_smart_temperature(1, &kelvin) == kIOReturnNoResources);
    CHECK(stops == 2 && releases == 2 && kelvin == 0);
    scenario = queryFailure;
    CHECK(nvme_smart_temperature(1, &kelvin) == KERN_FAILURE);
    CHECK(stops == 3 && releases == 3 && kelvin == 0);
    scenario = readFailure;
    CHECK(nvme_smart_temperature(1, &kelvin) == kIOReturnOffline);
    CHECK(stops == 4 && releases == 4 && interfaces == 0 && kelvin == 0);

    scenario = success;
    CHECK(nvme_smart_temperature(1, &kelvin) == KERN_SUCCESS && kelvin == 315);
    CHECK(stops == 5 && releases == 5 && !active && interfaces == 0);
    return 0;
}
