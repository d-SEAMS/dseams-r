Register each libseams routine from the package init and resolve it in a second library that unloadNamespace does not unload.
External-pointer finalizers stay in the main library, which unloadNamespace does not unmap.
