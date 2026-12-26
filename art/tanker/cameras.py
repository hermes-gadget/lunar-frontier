"""Stage and camera references in Godot local metres. Yaw is unmodified."""
VIEWS={
    'tanker':{
        'alignment':{'position_m':[-1.402,13.701,-.913],'aim_m':[0.,17.72,0.],
            'up':[0.,0.,-1.],'vertical_fov_deg':65.,'near_m':.032,
            'mount':'AlignmentCamera','stage':'Adapter'}},
    'halcyon':{
        'boom':{'position_m':[11.57,1.71,4.07],'aim_m':[0.,-5.541,0.],
            'up':[0.,1.,0.],'vertical_fov_deg':76.,'near_m':.051,'mount':'BoomCamera'},
        'alignment':{'position_m':[2.108,.224,.451],'aim_m':[0.,-7.,0.],
            'up':[0.,0.,-1.],'vertical_fov_deg':57.,'near_m':.037,'mount':'DockCamera'},
        'window':{'position_m':[-6.83,3.532,-18.45],'aim_m':[0.,-2.413,0.],
            'up':[0.,1.,0.],'vertical_fov_deg':47.,'near_m':.045,'mount':'SightGallery'}}}
