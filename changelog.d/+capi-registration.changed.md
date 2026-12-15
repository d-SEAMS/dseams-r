Link the libseams registrar against the main library so the loader keeps that library mapped while the registrar is loaded.
External-pointer finalizers stay in the main library and run while that mapping is held.
