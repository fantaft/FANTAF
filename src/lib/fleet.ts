// Vehicle types accepted by the database (fleet_vehicle_add and fleet_vehicle_update check the same list).
export const VEHICLE_TYPES = ["truck_5t", "truck_10t", "truck_15t", "tipper", "flatbed", "trailer_40t", "other"] as const;
export type VehicleType = (typeof VEHICLE_TYPES)[number];
