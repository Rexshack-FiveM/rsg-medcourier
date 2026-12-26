-- The pharmacy and the customers. All places are the ones the game itself uses for its QuickiePharm deliveries (fm_content_tycoon_odd_jobs).
Config.Pharmacy = vector3(-356.68, -234.69, 37.47)
Config.Bays = { vector4(-359.27, -228.50, 36.27, 53.4), vector4(-356.30, -223.78, 36.29, 53.4), vector4(-360.36, -211.14, 36.05, 289.5) } -- where the car appears

-- at: where the courier hands the medicine over (on the ground). name: as the game calls the place, the same in every language.
-- far: outside the city. private: not a hospital. The list is read by number while a load is going, so change it only with the resource stopped.
Config.Customers = {
    { name = 'Central Los Santos Medical Center', at = vector3(306.60, -1432.94, 28.93) },
    { name = 'Mount Zonah Medical Center', at = vector3(-448.35, -340.97, 33.50) },
    { name = 'Pillbox Hill Medical Center', at = vector3(359.96, -584.93, 27.82) },
    { name = 'St. Fiacre Hospital', at = vector3(1150.90, -1529.89, 34.38) },
    { name = 'The Bay Care Center', at = vector3(-243.70, 6325.81, 31.43), far = true },
    { name = 'Sandy Shores Medical Center', at = vector3(1838.43, 3672.41, 33.28), far = true },
    { name = 'Eclipse Medical Tower', at = vector3(-677.90, 313.31, 82.08) },
    { name = 'Bahama Mamas', at = vector3(-1388.57, -586.62, 29.22), private = true },
    { name = 'Los Santos International Airport', at = vector3(-1042.90, -2746.17, 20.36), private = true },
    { name = 'The Diamond Casino & Resort', at = vector3(924.97, 46.47, 80.11), private = true },
    { name = 'Parsons Rehabilitation Center', at = vector3(-1520.78, 849.46, 180.59), private = true },
    { name = 'Pacific Bluffs Country Club', at = vector3(-3013.58, 76.24, 10.61), private = true },
    { name = 'Marlowe Vineyards', at = vector3(-1889.33, 2050.80, 139.99), private = true },
    { name = 'Rebel Radio', at = vector3(733.42, 2523.44, 72.22), private = true },
    { name = 'Pitchers', at = vector3(232.85, 336.83, 104.53), private = true },
    { name = 'Muscle Sands Gym', at = vector3(-1195.52, -1577.80, 3.61), private = true },
    { name = 'Wonderama Arcade', at = vector3(1695.48, 4785.14, 41.00), private = true },
}
